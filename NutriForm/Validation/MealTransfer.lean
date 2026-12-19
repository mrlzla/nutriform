module
public import NutriForm.Validation.Meals
public import NutriForm.Validation.KineticTransfer
public import NutriForm.Validation.Uncertainty
public import NutriForm.Insulin.MealSchedule

/-! Compare the earlier two-hour delivery approximation with explicit
drink times and compensation. Every Matsuda readout is fitted on Davis. -/
@[expose] public section
namespace NutriForm.Validation.MealTransfer
open Insulin Insulin.Integration Meals
open Insulin.MealSchedule (ServingPlan ofProduct)

structure Variant where
  name : String
  /-- False reproduces the earlier fixed two-hour delivery boundary. -/
  clock : Bool
  withMeal : Rat
  between : Rat
  deriving Repr

def variants (c : Rat) : List Variant :=
  [⟨"prior",false,0,0⟩,⟨"clock",true,0,0⟩,⟨"compensation",false,c,c⟩,
   ⟨"both",true,c,c⟩,⟨"half displaced",true,1/2,1/2⟩,
   ⟨"snack sensitivity",true,c,0⟩]

def run (m : Integration.Model) (v : Variant) (x : ServingPlan) (free fixed : Nat) :
    Option Integration.State := do
  let schedule := {x with
    delay := if v.clock then x.delay else 8,
    compensation := if x.delay == 0 then v.withMeal else v.between}
  Integration.run m (← MealSchedule.protocol schedule free fixed)

def readout (m : Integration.Model) (v : Variant) : Option Beverage.Line := do
  let pts ← Beverage.train.mapM fun r => do
    let s ← run m v (ofProduct hfcs (5*r.dose) 0 0) 12 2
    return Beverage.Point.mk (Integration.clamp s).required r.change
  Beverage.fitLine pts

/-- Two beverage arms in Price and three unique crossover periods
in NCT02974478. The German drinks differ from the Price product. -/
def holdouts : List (ServingPlan × Nat × Nat) :=
  [(ofProduct orange 125 0 0,12,2),(ofProduct sucrose 125 0 0,12,2),
   (⟨Matrix.pulpOrangeJuice,"OJ with meals",505/1000,100,0,0⟩,14,0),
   (⟨Matrix.pulpOrangeJuice,"OJ between meals",505/1000,100,4,0⟩,14,0),
   (⟨Matrix.sucroseDrink,"cola between meals",49/100,100,4,0⟩,14,0)]

structure Forecast where
  name : String
  matsuda : List Rat
  liver : List Rat
  deriving Repr

def forecast (m : Integration.Model) (v : Variant) : Option Forecast := do
  let l ← readout m v
  let ms ← holdouts.mapM fun (x,free,fixed) => do
    let s ← run m v x free fixed
    return l.intercept + l.slope * (Integration.clamp s).required
  let liver ← (Sugar.protocols.drop 2).mapM fun p => do
    let s ← run m v (ofProduct p.product p.grams 0 0) p.addDays p.replaceDays
    return Feeding.liverChange s.body.tissue.lipid * p.baselinePct / 100
  return ⟨v.name,ms,liver⟩

/-- Delay the multi-day simulations until the report is requested. -/
def forecasts (_ : Unit) : Option (List Forecast) := do
  let b ← KineticTransfer.calibrate {}
  let c ← Compensation.fitted
  (variants c).mapM (forecast b.model)

def comparisons (base f : Forecast) : Option (List Result) := do
  let cases := Uncertainty.price ++ Uncertainty.german
  guard (cases.length == f.matsuda.length && base.matsuda.length == cases.length)
  let ms := cases.zip (base.matsuda.zip f.matsuda) |>.map fun (r,a,b) =>
    Result.mk ("matsuda_" ++ f.name) r.study r.arm "index" r.observed a b
  let protocols := Sugar.protocols.drop 2
  guard (protocols.length == f.liver.length && base.liver.length == protocols.length)
  let liver ← (protocols.zip (base.liver.zip f.liver)).mapM fun (p,a,b) => do
    return Result.mk ("liver_" ++ f.name) "Davis" p.id "pp" (← Sugar.outcome p.id) a b
  return ms ++ liver

def groups (_ : Unit) : Option (List (String × List Result)) := do
  let first :: rest ← forecasts () | none
  (first :: rest).mapM fun f => do return (f.name,← comparisons first f)

def timingGap (rows : List Result) : Option Rat := do
  let [withMeal,between,_] := rows.filter (·.study == "Hohenheim") | none
  return withMeal.predicted - between.predicted

end NutriForm.Validation.MealTransfer
