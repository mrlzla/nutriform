module
public import NutriForm.Insulin.Integration

/-! Dose-dependent intestinal fructose absorption for aqueous sugar boluses.
Amounts are grams at the dose boundary and kcal in the simulator ledger. -/
@[expose] public section
namespace NutriForm.Insulin.DoseResponse

/-- Linear transition over one dose interval, clamped outside the interval. -/
def ramp (x start width : Rat) : Rat :=
  Dynamics.bounded 1 ((x - start) / width)

/-- Rumessen and Gudmand-Høyer 1986, Table 2, ten-subject column means.
The extrapolation holds pure fructose absorption at the last measured mean. -/
def pureAbsorbed (f : Rat) : Rat :=
  (135/10) * ramp f 0 15 + (65/10) * ramp f 15 10 +
    (745/100) * ramp f 25 (25/2) + (675/100) * ramp f (75/2) (25/2)

/-- Fraction of the pure-fructose shortfall recovered at a given glucose to
fructose ratio. Table 2 samples ratios 0, 1/4, 1/2 and 1 at 50 g fructose.
Transfer to other doses assumes the recovered fraction follows this ratio. -/
def rescue (ratio : Rat) : Rat :=
  (44/158) * ramp ratio 0 (1/4) + (49/158) * ramp ratio (1/4) (1/4) +
    (65/158) * ramp ratio (1/2) (1/2)

def absorbedFructose (g f : Rat) : Rat :=
  let dose := max 0 f
  let pure := pureAbsorbed dose
  Dynamics.bounded dose (pure + (dose - pure) * rescue (g / dose))

/-- The glucose share is available to the usual simulator. Only the fructose
shortfall is removed. Matrix timing and isotope routing use the surviving dose. -/
def availableMeal (a : Integration.Meal) : Integration.Meal :=
  let fructose := a.grams * a.food.fructoseShare
  let other := a.grams - fructose
  let absorbed := absorbedFructose other fructose
  let available := other + absorbed
  ⟨{a.food with fructoseShare := absorbed / available}, available⟩

structure Trajectory where
  body : Integration.Body := {}
  /-- Cumulative ingested energy unavailable to the modeled body. -/
  unabsorbed : Rat := 0
  deriving Repr, DecidableEq

def step (p : Dynamics.Settings) (m : Integration.Model) (u : Dynamics.Input)
    (t : Trajectory) (a : Integration.Meal) : Option Trajectory := do
  guard (0 ≤ a.grams ∧ 0 ≤ a.food.fructoseShare ∧ a.food.fructoseShare ≤ 1)
  let assimilated := if m.tracer then availableMeal a else a
  let body ← Integration.step p m u t.body assimilated
  return ⟨body, t.unabsorbed + 4*(a.grams - assimilated.grams)⟩

/-- Add one dose per six-hour block to the maintenance background. -/
def simulate (drink : Drinks.Drink) (gramsPerDose : Rat) (steps : Nat) :
    Option Trajectory := do
  guard (0 ≤ gramsPerDose)
  let meal : Integration.Meal := ⟨⟨reprStr drink, drink.fructoseShare, 1⟩, gramsPerDose⟩
  (List.range steps).foldlM
    (fun t _ => step Dynamics.standard Integration.full Dynamics.maintenance t meal) {}

end NutriForm.Insulin.DoseResponse
