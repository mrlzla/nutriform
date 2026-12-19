module
public import NutriForm.Insulin.MealSchedule

/-! Conditional meal feedback. Separate first-hour hormone readouts, energy
displacement and changes in insulin action. No hormone area enters a kcal pool. -/
@[expose] public section
namespace NutriForm.Insulin.Regulation
open Integration

structure Hormones where
  glp : Rat  -- total GLP-1
  gip : Rat
  ghrelin : Rat  -- acylated
  deriving Repr, DecidableEq

/-- Yau 2017 §3.3, first-hour signed incremental areas, pg·min/mL.
The water response is an intercept, not an absence of hormonal change. -/
def water : Hormones := ⟨4032/10,-59/10,-18924/10⟩
def glucose36 : Hormones := ⟨5198/10,22248/10,-30286/10⟩
def fructose36 : Hormones := ⟨4479/10,508/10,-20633/10⟩

def hormone (read : Hormones → Rat) (g f : Rat) : Rat :=
  read water + ((read glucose36-read water)*g + (read fructose36-read water)*f)/36

def signals (g f : Rat) : Hormones :=
  ⟨hormone Hormones.glp g f,hormone Hormones.gip g f,hormone Hormones.ghrelin g f⟩

/-- A relative GIP response used as a single-feature insulin predictor.
The Yau water and glucose means set both intercept and scale. -/
def insulinFromGIP (h : Hormones) : Rat :=
  -18562/10 + (593425/10 + 18562/10) * (h.gip-water.gip)/(glucose36.gip-water.gip)

inductive Path where
  | energy | glp | ghrelin | combined
  deriving Repr, DecidableEq

def paths := [Path.energy,.glp,.ghrelin,.combined]

def Path.name : Path → String
  | .energy => "energy"
  | .glp => "GLP-1"
  | .ghrelin => "ghrelin"
  | .combined => "equal mixture"

/-- Glucose and fructose equivalents per gram of carbohydrate. Unclassified
carbohydrate has no hormone coefficient. Energy still counts the entire preload. -/
structure Mix where
  g : Rat
  f : Rat
  deriving Repr

def Mix.ofDrink (d : Drinks.Drink) : Mix := ⟨d.glucoseShare,d.fructoseShare⟩

def Mix.signal (m : Mix) := signals (36*m.g) (36*m.f)

def strength (p : Path) (m : Mix) : Rat :=
  let s := m.signal
  let ref := signals 18 18
  let glp := (s.glp-water.glp)/(ref.glp-water.glp)
  let suppression := (water.ghrelin-s.ghrelin)/(water.ghrelin-ref.ghrelin)
  match p with
  | .energy => 1
  | .glp => glp
  | .ghrelin => suppression
  | .combined => (glp+suppression)/2

structure Kernel where
  scale : Rat
  offset : Rat
  deriving Repr, DecidableEq

/-- Fit displacement fraction = scale × strength / (offset + minutes).
Gadah drink 60% at 20 min and Soenen sucrose-based drink 45% at 50 min.
Each mechanism is refitted at both anchors. -/
def calibrate (p : Path) : Option Kernel := do
  let early := 60/100 / strength p ⟨1/2,1/2⟩
  let late := 45/100 / strength p ⟨64/100,36/100⟩
  guard (0 < late ∧ late < early)
  let k := (50*late-20*early)/(early-late)
  guard (0 < k)
  return ⟨early*(k+20),k⟩

def Kernel.rate (k : Kernel) (minutes : Rat) := k.scale/(k.offset+minutes)

def displacement (p : Path) (k : Kernel) (mix : Mix) (minutes calories : Rat) :=
  calories * strength p mix * k.rate minutes

/-- The glucose response to identical meals varies over the waking day.
Qian et al. separated behavioral phase, biological phase and misalignment.
The midpoint is linear interpolation. The fourth block retains only any misalignment penalty. -/
inductive Phase where
  | breakfast | lunch | dinner | night
  deriving Repr, DecidableEq

def Phase.position : Phase → Rat
  | .breakfast | .night => 0
  | .lunch => 1/2
  | .dinner => 1

structure Clock where
  enabled : Bool := true
  inverted : Bool := false
  deriving Repr, DecidableEq

def sensitivity (c : Clock) (phase : Phase) :=
  if c.enabled then (1 - 254/1000*phase.position) * (if c.inverted then 835/1000 else 1)
  else (1 : Rat)

def responsivity (c : Clock) (phase : Phase) : Rat :=
  if !c.enabled || phase == .night then 1
  else
    let bio := if c.inverted then 1-phase.position else phase.position
    (1+147/1000*phase.position)*(1-147/1000*bio)

def settings (base : Dynamics.Settings) (clock : Clock) (phase : Phase) : Dynamics.Settings :=
  let s := sensitivity clock phase
  {base with
    hepaticResponse := base.hepaticResponse*s
    peripheralResponse := base.peripheralResponse*s
    feedback := base.feedback*responsivity clock phase}

structure Appetite where
  /-- Signed deviation in consumed energy at the last feeding, kcal. -/
  previous : Rat := 0
  deriving Repr

structure Event where
  displaced : Rat
  remaining : Rat
  next : Appetite
  deriving Repr

/-- Signed feedback from the last realized meal, including the preload.
The response to an earlier solid meal is a transfer assumption. The meal
cannot give up more background carbohydrate than it contains. -/
def eat (p : Path) (k : Kernel) (mix : Mix) (preload delay elapsed : Rat)
    (a : Appetite) : Event :=
  let reduction := displacement p k mix delay preload + a.previous*k.rate elapsed
  let actual := Dynamics.bounded 250 reduction
  ⟨actual,250-actual,⟨preload-actual⟩⟩

structure State where
  body : Integration.Body := {}
  memory : Adaptation.Memory := {}
  appetite : Appetite := {}
  deriving Repr

structure Frame where
  state : State
  displaced : List Rat
  net : Rat
  deriving Repr

structure Plan where
  product : Product
  dailyGrams : Rat
  leadMinutes : Rat
  path : Path := .energy
  clock : Clock := {}
  deriving Repr

/-- Three preloads per day. Each preload opens a six-hour block and the
meal follows within that block. The overnight block has no new preload.
Background energy, uptake and delayed carbohydrate use the existing ledger. -/
def day (model : Integration.Model) (x : Plan) (s : State) : Option Frame := do
  guard (0 ≤ x.dailyGrams ∧ 0 ≤ x.leadMinutes ∧ x.leadMinutes < 360)
  let k ← calibrate x.path
  let mix := Mix.ofDrink x.product.drink
  let d ← MealSchedule.prepare (MealSchedule.ofProduct x.product x.dailyGrams 0 0)
  let meal : Meal := ⟨d.food,(d.grams-d.unabsorbed)/3⟩
  let update := eat x.path k mix (4*d.grams/3) x.leadMinutes
  let b := update 720 s.appetite
  let l := update 360 b.next
  let e := update 360 l.next
  let net := d.net - (b.displaced+l.displaced+e.displaced)
  let mem ← Adaptation.roll s.memory ⟨quiet,net⟩
  let base := Adaptation.settings Dynamics.standard (Adaptation.overnight s.memory quiet.sleepHours)
  let t ← Integration.step (settings base x.clock .breakfast) model
    {Dynamics.maintenance with carb := b.remaining} s.body meal
  let t ← Integration.step (settings base x.clock .lunch) model
    {Dynamics.maintenance with carb := l.remaining} t meal
  let t ← Integration.step (settings base x.clock .dinner) model
    {Dynamics.maintenance with carb := e.remaining} t meal
  let t ← Integration.step (settings base x.clock .night) model Dynamics.maintenance t {meal with grams := 0}
  return ⟨⟨t,mem,e.next⟩,[b.displaced,l.displaced,e.displaced],net⟩

end NutriForm.Insulin.Regulation
