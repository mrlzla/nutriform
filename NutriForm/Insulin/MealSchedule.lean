module
public import NutriForm.Insulin.DoseResponse
public import NutriForm.Insulin.FiberKinetics

/-! A drink is taken a specified number of 30-minute slots after the
opening meal of each of the first three six-hour blocks. -/
@[expose] public section
namespace NutriForm.Insulin.MealSchedule
open Integration

def slots : Nat := 12

def deliveries (a : FiberKinetics.KineticParameters) (count : Nat) : List Rat :=
  let cumulative := FiberKinetics.releasedBy (max 1 a.gastricHalfMinutesSquared)
  (List.range count).map fun (i : Nat) =>
    let t : Rat := i * Matrix.binMinutes
    cumulative (t+Matrix.binMinutes) - cumulative t

def window (p : Matrix.Processing) (count : Nat) : Matrix.Absorption :=
  let a := FiberKinetics.settingsFor p {}
  Matrix.run a.intestinalPerBin ⟨1,0⟩ (deliveries a count)

structure ServingPlan where
  processing : Matrix.Processing
  label : String
  fructoseShare : Rat
  gramsPerDay : Rat
  /-- Index zero is the meal. Index four is two hours later. -/
  delay : Nat
  compensation : Rat
  deriving Repr

def ofProduct (p : Product) (grams : Rat) (delay : Nat) (compensation : Rat) : ServingPlan :=
  ⟨p.processing,p.id,p.drink.fructoseShare,grams,delay,compensation⟩

/-- An empty window is not a valid feeding time. The residual after the
last half-hour is carried by Integration.deliver into the next block. -/
def prepare (x : ServingPlan) : Option Integration.Day := do
  guard (x.delay < slots ∧ 0 ≤ x.fructoseShare ∧ x.fructoseShare ≤ 1 ∧ 0 ≤ x.gramsPerDay)
  let fast := (window x.processing (slots-x.delay)).bins.sum
  let meal := DoseResponse.availableMeal ⟨⟨x.label,x.fructoseShare,fast⟩,x.gramsPerDay / 3⟩
  let d : Integration.Day :=
    {food := meal.food, grams := x.gramsPerDay,
     compensation := x.compensation, unabsorbed := x.gramsPerDay - 3*meal.grams}
  guard (d.background.valid ∧ 0 ≤ d.unabsorbed ∧ d.unabsorbed ≤ d.grams)
  return d

def protocol (x : ServingPlan) (free fixed : Nat) : Option (List Integration.Day) := do
  let d ← prepare x
  let controlled := {d with compensation := 0, mode := .replace}
  guard (fixed == 0 || decide controlled.background.valid)
  return List.replicate free d ++ List.replicate fixed controlled

end NutriForm.Insulin.MealSchedule
