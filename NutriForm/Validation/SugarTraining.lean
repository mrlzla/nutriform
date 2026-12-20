module
public import NutriForm.Insulin.Products
public import NutriForm.Validation.Beverage

/-! The two fits use distinct experiments and distinct quantities. No test
outcomes are used to choose parameters. See docs/TRANSFER.md. -/
@[expose] public section
namespace NutriForm.Validation.Sugar
open Insulin.Integration

/-- Sobrecases et al. PMID 20483648. Model their +35% intervention
against the existing 2000 kcal reference intake, in four equal servings.
The measured change is relative to the isocaloric protocol. -/
def fitDose : Rat := 2000 * (35/100) / 4
def fitTarget : Rat := 16
def trainingPlan := protocol fructose fitDose 4 7 0

def relativeLiver (m : Model) (plan : List Day) : Option Rat := do
  let s ← Insulin.Integration.run m plan
  return Insulin.Feeding.liverChange s.body.tissue.lipid

structure Fit where
  model : Model
  predicted : Rat
  deriving Repr, DecidableEq

def Fit.error (c : Fit) := (c.predicted - fitTarget).abs

/-- Calibrate just one effective retention parameter. Do not select the
strength of processing or adaptation using the evaluation studies. -/
def retentionGrid : List Rat := (List.range 21).map (fun n : Nat => (n : Rat) / 100)

def choose (a b : Fit) := if b.error < a.error then b else a

def profile : Thunk (Option (List Fit)) := Thunk.mk fun _ =>
  retentionGrid.mapM fun retention => do
    let m := {full with retention}
    return ⟨m, ← relativeLiver m trainingPlan⟩

def best : Thunk (Option Fit) := Thunk.mk fun _ => do
  let first :: rest ← profile.get | none
  return rest.foldl choose first

/-- Clamp requirement is an uncalibrated predictor. An affine observation
model is fitted to the Davis HFCS dose groups only, separately for every model.
The pilot outcomes do not influence this calibration. -/
def signal (m : Model) (p : Product) (dose : Rat) (servings : Nat := 3) : Option Rat := do
  let grams := 2000 * dose / 400
  let s ← Insulin.Integration.run m (protocol p grams servings 12 2)
  return (Insulin.Integration.clamp s).required

def fitReadout (m : Model) (servings : Nat := 3) : Option Beverage.Line := do
  let points ← Beverage.train.mapM fun row => do
    let predictor ← signal m hfcs row.dose servings
    pure (Beverage.Point.mk predictor row.change)
  Beverage.fitLine points

def matsuda (m : Model) (l : Beverage.Line) (p : Product) (servings : Nat := 3) : Option Rat := do
  return l.intercept + l.slope * (← signal m p 25 servings)


/-- Only protocol inputs and initial liver fat. Baseline for Johnston is at
entry; the post-washout absolute mean was not tabulated. -/
structure Protocol where
  id : String
  product : Product
  grams : Rat
  servings : Nat
  addDays : Nat
  replaceDays : Nat
  baselinePct : Rat
  deriving Repr

def protocols : List Protocol :=
  [⟨"Johnston fructose", fructose, 2176/10, 4, 14, 0, 720/100⟩,
   ⟨"Johnston glucose", glucose, 2155/10, 4, 14, 0, 798/100⟩,
   ⟨"Davis HFCS 10%", hfcs, 2323*10/400, 3, 12, 3, 12/10⟩,
   ⟨"Davis HFCS 17.5%", hfcs, 2326*175/4000, 3, 12, 3, 14/10⟩,
   ⟨"Davis HFCS 25%", hfcs, 2390*25/400, 3, 12, 3, 23/10⟩]

def project (m : Model) (x : Protocol) : Option Rat := do
  let plan := protocol x.product x.grams x.servings x.addDays x.replaceDays
  return (← relativeLiver m plan) * x.baselinePct / 100

structure Forecast where
  name : String
  liver : List Rat
  oj : Rat
  sucroseChange : Rat
  deriving Repr

def forecast (label : String) (m : Model) (legacySchedule : Bool := false) : Option Forecast := do
  let n := if legacySchedule then 4 else 3
  let liver ← protocols.mapM fun x =>
    project m (if legacySchedule then {x with servings := 4} else x)
  let l ← fitReadout m n
  return ⟨label, liver, ← matsuda m l orange n, ← matsuda m l sucrose n⟩

def forecasts : Thunk (Option (List Forecast)) := Thunk.mk fun _ => do
  let c ← best.get
  let arms := [("prior", original), ("tracer", tracerOnly), ("matrix", withMatrix),
    ("adaptation", full), ("fitted", c.model)]
  let legacy ← forecast "legacy" original true
  return legacy :: (← arms.mapM fun pair => forecast pair.1 pair.2)

end NutriForm.Validation.Sugar
