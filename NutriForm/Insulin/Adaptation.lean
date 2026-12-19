module
public import NutriForm.Insulin.Context

/-! Daily carryover from exercise, prior sleep opportunities and energy balance.
The memories modify controller coefficients and have no energy content. -/
@[expose] public section
namespace NutriForm.Insulin.Adaptation

open Dynamics Context

structure Memory where
  residual : Rat := 0
  fitness : Rat := 0
  sleepDebt : Rat := 0
  surplus : Rat := 0
  deriving Repr, DecidableEq

def Memory.rested : Memory := {}

def Memory.valid (m : Memory) : Prop :=
  (0 ≤ m.residual ∧ m.residual ≤ 1) ∧ (0 ≤ m.fitness ∧ m.fitness ≤ 1) ∧
  (0 ≤ m.sleepDebt ∧ m.sleepDebt ≤ 9) ∧ (0 ≤ m.surplus ∧ m.surplus ≤ 2)

instance (m : Memory) : Decidable m.valid := by unfold Memory.valid; infer_instance

structure Day where
  session : Session
  netSurplus : Rat
  deriving Repr, DecidableEq

/-- Sleep opportunity may include extended time in bed on recovery days.
Net energy in kcal/day is signed and already accounts for the session cost. -/
def Day.valid (d : Day) : Prop :=
  0 ≤ d.session.minutes ∧ d.session.minutes ≤ 360 ∧ 0 < d.session.kg ∧
  4 ≤ d.session.sleepHours ∧ d.session.sleepHours ≤ 12 ∧
  0 ≤ d.session.fuelShare ∧ d.session.fuelShare ≤ 1

instance (d : Day) : Decidable d.valid := by unfold Day.valid; infer_instance

/-- Gross exercise kcal for the response model. Quiet sitting contributes zero.
The energy ledger still uses the net-of-sitting `Session.cost`. -/
def exerciseKcal (x : Session) : Rat :=
  if x.activity = .sitting then 0 else x.activity.met * x.kg * x.minutes / 60

def sleepDebtNext (previous hours : Rat) : Rat :=
  bounded 9 (9/10 * previous + 17/2 - hours)

/-- If the supplied sleep opportunity has already elapsed, update its
contribution before the day's first block. Roll still takes the opening memory. -/
def overnight (m : Memory) (hours : Rat) : Memory :=
  {m with sleepDebt := sleepDebtNext m.sleepDebt hours}

/-- `exercise` is gross exercise kcal, `hours` is hours in bed, and `net`
is signed kcal/day. The coefficients and their calibration are documented in
`docs/ADAPTATION.md`. This bounded kernel is shared by the study protocols
and by sessions whose expenditure is estimated from METs. -/
def update (m : Memory) (exercise hours net : Rat) : Memory :=
  let dose := bounded 1 (exercise / 350)
  let newSurplus := bounded 2 (net / 1250)
  ⟨bounded 1 (3/8 * m.residual + dose),
   bounded 1 (27/28 * m.fitness + dose/14),
   sleepDebtNext m.sleepDebt hours,
   bounded 2 (6/7 * m.surplus + newSurplus/7)⟩

def roll (m : Memory) (d : Day) : Option Memory :=
  if m.valid ∧ d.valid then
    some (update m (exerciseKcal d.session) d.session.sleepHours d.netSurplus)
  else none

def rollSchedule (m : Memory) (days : List Day) : Option Memory :=
  if m.valid then days.foldlM roll m else none

def hepaticFactor (m : Memory) : Rat :=
  (1 - (1 - 36/44) * (m.sleepDebt / (9/2))) / (1 + (1081/1000) * m.surplus)

def peripheralFactor (m : Memory) : Rat :=
  (1 + (27/80) * m.residual + (7/40) * m.fitness) *
    (1 - (1 - 325/407) * (m.sleepDebt / (9/2))) * (1 - (106/1000) * m.surplus)

def settings (p : Settings) (m : Memory) : Settings :=
  {p with
    hepaticResponse := p.hepaticResponse * hepaticFactor m
    peripheralResponse := p.peripheralResponse * peripheralFactor m}

def activeSettings (p : Settings) (m : Memory) (x : Session) : Settings :=
  {settings p m with contraction := x.fuelShare * x.cost}

/-- Previous Context controller within its supported sleep range, extended at
the rested value for longer sleep. Exercise contraction remains in the active
block. This baseline uses no between-day response memories. -/
def oldSettings (p : Settings) (hours : Rat) : Settings :=
  Context.sleepSettings p (min (17/2) (max 4 hours))

structure State where
  tissue : Dynamics.State
  memory : Memory := Memory.rested
  deriving Repr, DecidableEq

/-- One Context day with a common input across four blocks. Sleep is known at
opening, the session occurs in block 3, and exercise and surplus carry over
after closing. The day's signed surplus comes from exactly these four inputs. -/
def runDay (p : Settings) (s : State) (u : Input) (x : Session) : Option State := do
  let d : Day := ⟨x, 4 * u.net - x.cost⟩
  let next ← roll s.memory d
  let morning := overnight s.memory x.sleepHours
  let ordinary := settings p morning
  let a ← Dynamics.run ordinary s.tissue [u,u]
  let b ← Dynamics.run (activeSettings p morning x) a.state [Context.activeInput u x]
  let c ← Dynamics.run ordinary b.state [u]
  return ⟨c.state, next⟩

def runSchedule (p : Settings) (s : State) (schedule : List (Input × Session)) :
    Option (List State) :=
  match schedule with
  | [] => some []
  | (u, x) :: remaining => do
    let day ← runDay p s u x
    let trace ← runSchedule p day remaining
    return day :: trace

namespace Evidence

structure Result where
  label : String
  observed : Rat
  predicted : Rat
  old : Rat
  deriving Repr, DecidableEq

def Result.error (r : Result) : Rat := max (r.predicted - r.observed) (r.observed - r.predicted)
def Result.oldError (r : Result) : Rat := max (r.old - r.observed) (r.observed - r.old)

def repeats (m : Memory) (days : Nat) (exercise hours net : Rat) : Memory :=
  (List.replicate days ()).foldl (fun carry _ => update carry exercise hours net) m

def sleepProtocol (n : Nat) (hours : Rat) : Memory :=
  repeats Memory.rested n 0 hours 0

def training (m : Memory) (days : Nat) (exercise : Rat) : Memory :=
  repeats m days exercise (17/2) 0

def overfeeding (days : Nat) (net : Rat) : Memory :=
  repeats Memory.rested days 0 (17/2) net

def diPietro : Memory :=
  let weeks := (List.replicate 38 ()).foldl
    (fun m _ => training (training m 4 300) 3 0) Memory.rested
  training (training weeks 4 300) 2 0

def anchors : List Result :=
  let donga := sleepProtocol 1 4
  [⟨"Newsom EX50 peripheral", 135/100, peripheralFactor (training Memory.rested 1 350), 1⟩,
   ⟨"DiPietro high-intensity peripheral", 121/100, peripheralFactor diPietro, 1⟩,
   ⟨"Donga hepatic", 36/44, hepaticFactor donga, 36/44⟩,
   ⟨"Donga peripheral", 325/407, peripheralFactor donga, 325/407⟩,
   ⟨"Brons hepatic", 687/1137, hepaticFactor (overfeeding 5 (5900 / (4184/1000))), 1⟩,
   ⟨"Tam peripheral", 489/546, peripheralFactor (overfeeding 28 1250), 1⟩]

def heldOut : List Result :=
  let kirwanKcal : Rat := (903/10) * (6 + 38/10) / 2
  let kirwan := training Memory.rested 7 kirwanKcal
  let nessRestricted := sleepProtocol 5 5
  let nessRecovered := repeats nessRestricted 2 0 10 0
  let raoControl := sleepProtocol 5 8
  let raoRestricted := sleepProtocol 5 4
  [⟨"Kirwan clamp GDR 40 mU", 267/184, peripheralFactor kirwan, 1⟩,
   ⟨"Kirwan clamp GDR 1000 mU", 884/757, peripheralFactor kirwan, 1⟩,
   ⟨"Buxton clamp SI", 89/100, peripheralFactor (sleepProtocol 7 5),
      (oldSettings standard 5).peripheralResponse⟩,
   ⟨"Ness IVGTT SI after restriction", 380/613, peripheralFactor nessRestricted,
      (oldSettings standard 5).peripheralResponse⟩,
   ⟨"Ness IVGTT SI after recovery", 375/613, peripheralFactor nessRecovered,
      (oldSettings standard 10).peripheralResponse⟩,
   ⟨"Rao clamp peripheral SI", 71/100, peripheralFactor raoRestricted / peripheralFactor raoControl,
      (oldSettings standard 4).peripheralResponse / (oldSettings standard 8).peripheralResponse⟩,
   ⟨"Rao inverse clamp EGP", 30/19, hepaticFactor raoRestricted / hepaticFactor raoControl,
      (oldSettings standard 4).hepaticResponse / (oldSettings standard 8).hepaticResponse⟩,
   ⟨"Smith inverse fasting hepatic index", 83/109,
      hepaticFactor (overfeeding 1 ((14625 - 11094) / (4184/1000))), 1⟩]

/-- Illustrative unweighted mean of absolute differences in protocol ratios. -/
def meanError (results : List Result) (error : Result → Rat) : Rat :=
  (results.map error).sum / results.length

end Evidence

def milli (x : Rat) : String :=
  let n := (1000 * x.abs + 1/2).floor.toNat
  let f := (toString (1000 + n % 1000)).drop 1
  let sign := if x < 0 && n > 0 then "-" else ""
  s!"{sign}{n / 1000}.{f}"

def summary : String :=
  let line (r : Evidence.Result) :=
    s!"{r.label}: {milli r.observed} / {milli r.predicted} / {milli r.old}"
  let rows := String.intercalate "\n" (Evidence.heldOut.map line)
  let newMAE := Evidence.meanError Evidence.heldOut Evidence.Result.error
  let oldMAE := Evidence.meanError Evidence.heldOut Evidence.Result.oldError
  s!"Held-out response ratios (observed / adaptation / old)\n{rows}\n" ++
  s!"Mean absolute ratio error: {milli newMAE} / {milli oldMAE}"

def demoSchedule : List (Input × Session) :=
  let surplus : Input := {maintenance with unsat := maintenance.unsat + 175}
  let cycle : Session := ⟨.cycle, 45, 80, 5, 1/2⟩
  let brisk : Session := ⟨.brisk, 50, 80, 5, 1/2⟩
  let rest : Session := ⟨.sitting, 0, 80, 10, 0⟩
  [(surplus, cycle), (surplus, brisk), (surplus, cycle), (maintenance, rest), (maintenance, rest)]

def demo : String :=
  match runSchedule standard ⟨reference, Memory.rested⟩ demoSchedule with
  | none => "Invalid adaptation trajectory"
  | some trace =>
    let rows := trace.zipIdx.map fun (s, i) =>
      let m := s.memory
      s!"Day {i+1}: {milli m.residual} / {milli m.fitness} / {milli m.sleepDebt} / " ++
      s!"{milli m.surplus} / {milli (hepaticFactor m)} / {milli (peripheralFactor m)} / " ++
      s!"{milli s.tissue.total} / {milli s.tissue.insulin}"
    "Mixed schedule, closing values\n" ++
      "Residual / fitness / sleep debt h / surplus / hepatic response / peripheral response / " ++
      "total kcal / insulin pmol/L\n" ++ String.intercalate "\n" rows

end NutriForm.Insulin.Adaptation
