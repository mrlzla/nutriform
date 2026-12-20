module
public import NutriForm.Validation.Sensitivity
public import NutriForm.Paths
public import NutriForm.Validation.CausalCrossover

/-! First-period assignment, early intake and later outcomes in two NIH ward trials. -/
@[expose] public section
namespace NutriForm.Validation.MediationWard

open CausalCrossover (parseDecimal scale)

def endpoints : List (String × String) :=
  [("fasting_homa_ir", "index"), ("weight_day14_minus_day8", "kg"),
   ("matsuda", "index"), ("fasting_nefa", "mmol/L")]

def studies : List (String × String × String × Nat) :=
  [("UPF", "PROC", "UNPROC", 10), ("LCLF", "LC", "LF", 6)]

structure Observation where
  active : Bool
  baseline : Float
  mediator : Float
  outcome : Float
  deriving Inhabited

structure Record where
  study : String
  endpoint : String
  person : Nat
  active : Bool
  intake : Float
  baseline : Float
  outcome : Option Float
  visitDay : Nat
  deriving Inhabited

def Record.observation (r : Record) : Option Observation := do
  return ⟨r.active, r.baseline, r.intake / 100, ← r.outcome⟩

def parse (line : String) : Option Record := do
  let [s, e, unit, p, a, m, x, y, d] := line.splitOn "\t" | none
  guard (studies.any (·.1 == s) && endpoints.contains (e, unit) && ["0", "1"].contains a)
  let person ← p.toNat?
  let day ← d.toNat?
  let decimal := fun v => (parseDecimal v).map fun i => i.toFloat / scale
  let mediator ← decimal m
  let baseline ← decimal x
  let outcome ← if y == "NA" then some none else some <$> decimal y
  guard (person > 0 && mediator > 0 && baseline > 0)
  guard (if e == "weight_day14_minus_day8" then day == 14 && outcome.isSome
         else if s == "UPF" then day == 0
         else if outcome.isNone then day == 0
         else [12, 14, 15].contains day)
  guard (e == "weight_day14_minus_day8" || outcome.all (· > 0))
  return ⟨s, e, person, a == "1", mediator, baseline, outcome, day⟩

abbrev Sample := Array Observation

def mean (xs : Sample) (f : Observation → Float) : Float :=
  (xs.map f).sum / xs.size.toFloat

def sq (x : Float) : Float := x * x

def center (xs : Sample) : Observation :=
  ⟨xs[0]!.active, mean xs (·.baseline), mean xs (·.mediator), mean xs (·.outcome)⟩

def subtract (r c : Observation) : Observation :=
  ⟨r.active, r.baseline - c.baseline, r.mediator - c.mediator, r.outcome - c.outcome⟩

structure Fit where
  active : Observation
  reference : Observation
  intakeBaseline : Float
  outcomeBaseline : Float
  mediatorSlope : Float
  residualIntakeScale : Float
  residualOutcomeScale : Float

/-- Demean within assignment groups. Partial out baseline before estimating the
    intake slope, which gives the same coefficients as the full additive OLS. -/
def fit (active reference : Sample) : Option Fit := do
  guard (active.size ≥ 2 && reference.size ≥ 2)
  let a := center active
  let r := center reference
  let rows := active.map (subtract · a) ++ reference.map (subtract · r)
  let xx := (rows.map fun o => sq o.baseline).sum
  guard (xx > 1e-12)
  let xM := (rows.map fun o => o.baseline * o.mediator).sum / xx
  let xY := (rows.map fun o => o.baseline * o.outcome).sum / xx
  let m := rows.map fun o => o.mediator - xM * o.baseline
  let y := rows.map fun o => o.outcome - xY * o.baseline
  let mm := (m.map sq).sum
  guard (mm > 1e-12)
  let b := (m.zipWith (· * ·) y).sum / mm
  let sse := (m.zipWith (fun mr yr => sq (yr - b * mr)) y).sum
  let n := rows.size.toFloat
  guard ([b, xM, xY, sse].all Float.isFinite)
  return ⟨a, r, xM, xY, b, (mm / n).sqrt, (sse / n).sqrt⟩

def Fit.rawA (f : Fit) : Float := 100 * (f.active.mediator - f.reference.mediator)

def Fit.rawTotal (f : Fit) : Float := f.active.outcome - f.reference.outcome

def Fit.a (f : Fit) : Float :=
  f.rawA / 100 - f.intakeBaseline * (f.active.baseline - f.reference.baseline)

def Fit.total (f : Fit) : Float :=
  f.rawTotal - f.outcomeBaseline * (f.active.baseline - f.reference.baseline)

def Fit.direct (f : Fit) : Float :=
  f.active.outcome - f.reference.outcome -
    (f.outcomeBaseline - f.mediatorSlope * f.intakeBaseline) * (f.active.baseline - f.reference.baseline) -
    f.mediatorSlope * (f.active.mediator - f.reference.mediator)

def Fit.indirect (f : Fit) : Float := f.a * f.mediatorSlope

def Fit.indirectAt (f : Fit) (rho : Rat) : Option String := do
  let ratio := f.residualOutcomeScale / f.residualIntakeScale
  let effects ← Sensitivity.evaluateFit f.a f.mediatorSlope f.total ratio rho
  return Sensitivity.decimal effects.indirect

def Fit.nullRho (f : Fit) : Option Float := do
  let b := f.mediatorSlope * f.residualIntakeScale
  let denominator := (sq b + sq f.residualOutcomeScale).sqrt
  guard (denominator > 0)
  return b / denominator

def Fit.predict (f : Fit) (test : Observation) (addIntake : Bool) : Float :=
  let center := if test.active then f.active else f.reference
  let row := subtract test center
  let base := center.outcome + f.outcomeBaseline * row.baseline
  if addIntake then base + f.mediatorSlope * (row.mediator - f.intakeBaseline * row.baseline) else base

structure Score where
  rmseBase : Float
  rmseIntake : Float
  maeBase : Float
  maeIntake : Float

def leaveOneOut (active reference : Sample) : Option Score := do
  let mut errors : Array (Float × Float) := #[]
  for (group, isActive) in [(active, true), (reference, false)] do
    for i in [:group.size] do
      let train := group.eraseIdx! i
      let f ← if isActive then fit train reference else fit active train
      let test := group[i]!
      errors := errors.push (f.predict test false - test.outcome, f.predict test true - test.outcome)
  let n := errors.size.toFloat
  let rmse := fun f => (((errors.map (sq ∘ f)).sum) / n).sqrt
  let mae := fun f => (errors.map (Float.abs ∘ f)).sum / n
  return ⟨rmse Prod.fst, rmse Prod.snd, mae Prod.fst, mae Prod.snd⟩

def resample (xs : Sample) (g : StdGen) : Sample × StdGen := Id.run do
  let mut state := g
  let mut result := #[]
  for _ in [:xs.size] do
    let (i, next) := randNat state 0 (xs.size - 1)
    result := result.push xs[i]!
    state := next
  return (result, state)

def bootstrapDraws : Nat := 4000

def bootstrap (active reference : Sample) : Array Fit := Id.run do
  let mut state := mkStdGen 20261220
  let mut result := #[]
  for _ in [:bootstrapDraws] do
    let (a, next) := resample active state
    let (r, following) := resample reference next
    state := following
    if let some fit := fit a r then result := result.push fit
  return result

def bounds (fits : Array Fit) (f : Fit → Float) : String :=
  let sorted := (fits.map f).qsort
  let last := sorted.size - 1
  s!"{sorted[last / 40]!},{sorted[last * 39 / 40]!}"

def overlap (a r : Sample) : Nat × Nat :=
  let a := a.map (·.mediator)
  let r := r.map (·.mediator)
  let inRange := fun (x y : Array Float) =>
    let low := y.foldl min y[0]!
    let high := y.foldl max y[0]!
    x.countP fun v => low ≤ v && v ≤ high
  (inRange a r, inRange r a)

def reportEstimate (rows : Array Record) (key : String) : Option String := do
  let observations := rows.filterMap Record.observation
  let a := observations.filter (·.active)
  let r := observations.filter (!·.active)
  guard (a.size ≥ 4 && r.size ≥ 4)
  let f ← fit a r
  guard ((f.total - f.direct - f.indirect).abs < 1e-9)
  let draws := bootstrap a r
  guard (draws.size ≥ bootstrapDraws * 95 / 100)
  let validation ← leaveOneOut a r
  let (oa, or) := overlap a r
  let n15 := fun t => rows.countP fun v => v.active == t && v.outcome.isSome && v.visitDay == 15
  let counts := s!"{a.size},{r.size},{n15 true},{n15 false},{oa},{or},{draws.size}"
  let first := s!"{f.rawA},{bounds draws Fit.rawA},{100 * f.a},{bounds draws (fun fit => 100 * fit.a)}"
  let total := s!"{f.rawTotal},{bounds draws Fit.rawTotal},{f.total},{bounds draws Fit.total}"
  let effects := s!"{f.direct},{bounds draws Fit.direct},{f.indirect},{bounds draws Fit.indirect}"
  let rho := f.nullRho.map toString |>.getD "NA"
  let sensitivity := s!"{f.mediatorSlope},{rho},{← f.indirectAt (-1/5)},{← f.indirectAt (1/5)}"
  let rmseGain := if validation.rmseBase > 0 then
    toString ((1 - validation.rmseIntake / validation.rmseBase) * 100) else "NA"
  let scores := s!"{validation.rmseBase},{validation.rmseIntake},{rmseGain},{validation.maeBase},{validation.maeIntake}"
  return s!"{key},{counts},{first},{total},{effects},{sensitivity},{scores}"

def inputHeader : String := "study\tendpoint\tunit\tperson\tactive\tintake\tbaseline\toutcome\tvisit_day"

def outputHeader : String :=
  "study,active,reference,endpoint,unit,visit_window,roster_active,roster_reference,n_active,n_reference," ++
  "switch_day_active,switch_day_reference,intake_range_overlap_active,intake_range_overlap_reference,bootstrap_valid," ++
  "raw_assignment_intake_kcal_day,raw_intake_lo,raw_intake_hi,adjusted_assignment_intake_kcal_day,intake_lo,intake_hi," ++
  "raw_total,raw_total_lo,raw_total_hi,adjusted_total,total_lo,total_hi,direct,direct_lo,direct_hi,indirect,indirect_lo,indirect_hi," ++
  "outcome_slope_per_100_kcal_day,rho_zero_indirect,indirect_at_rho_minus_0_2,indirect_at_rho_plus_0_2," ++
  "loo_rmse_assignment_baseline,loo_rmse_add_intake,loo_rmse_gain_percent,loo_mae_assignment_baseline,loo_mae_add_intake"

def report (records : Array Record) : Option (Array String) := do
  let mut output := #[outputHeader]
  for (study, active, reference, nRef) in studies do
    let rows := records.filter (·.study == study)
    let weight := rows.filter (·.endpoint == "weight_day14_minus_day8")
    for (endpoint, unit) in endpoints do
      let cohort := rows.filter (·.endpoint == endpoint)
      guard (cohort.countP (·.active) == 10 && cohort.countP (!·.active) == nRef)
      guard ((cohort.map (·.person)).toList.eraseDups.length == cohort.size)
      guard (cohort.all fun r => weight.any fun w =>
        r.person == w.person && r.active == w.active && r.intake == w.intake)
      let key := s!"{study},{active},{reference},{endpoint},{unit}"
      output := output.push (← reportEstimate cohort s!"{key},period_one,10,{nRef}")
      if study == "LCLF" && endpoint != "weight_day14_minus_day8" then
        let strictlyBefore := cohort.filter fun r => r.visitDay == 12 || r.visitDay == 14
        output := output.push (← reportEstimate strictlyBefore s!"{key},before_switch_day,10,{nRef}")
  return output

def run : IO UInt32 := do
  let path : System.FilePath := (← NutriForm.Paths.data "build/mediation-ward/panel.tsv")
  unless ← path.pathExists do
    IO.eprintln "Prepare the public ward data with python scripts/prepare_mediation_ward.py."
    return 2
  let lines ← IO.FS.lines path
  unless lines[0]? == some inputHeader do
    IO.eprintln "Unrecognized ward mediation header."
    return 2
  let some records := (lines.extract 1 lines.size).mapM parse | do
    IO.eprintln "Malformed ward mediation record."
    return 2
  let some output := report records | do
    IO.eprintln "Ward roster, fit, or bootstrap validation failed."
    return 1
  for line in output do IO.println line
  return 0

end NutriForm.Validation.MediationWard
