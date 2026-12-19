module
public import NutriForm.Validation.Benchmark

/-! Apparent fecal fat loss. This empirical contrast is not a correction
to the independent LDL-C matrix forecast. -/
@[expose] public section
namespace NutriForm.Validation.DairyBalance

/-- Bendsen et al. 2008, PMID 18838979. Approximate prescribed calcium
contrast in mg/day and mean fecal fat in grams/day. -/
def calciumDifference : Rat := 2300-700
def excretionDifference : Rat := 115/10-54/10
def slope := excretionDifference / calciumDifference

structure Budget where
  fecal : Rat
  apparentAbsorbed : Rat
  deriving Repr

def forecast (addedCalciumMg dailyFatG referenceFecalG : Rat) : Option Budget := do
  guard (0 ≤ addedCalciumMg ∧ addedCalciumMg ≤ calciumDifference ∧
    0 < dailyFatG ∧ 0 ≤ referenceFecalG)
  let fecal := referenceFecalG + slope*addedCalciumMg
  guard (fecal ≤ dailyFatG)
  return ⟨fecal,dailyFatG-fecal⟩

def row (id arm : String) (delta observed : Rat) : Benchmark.Row :=
  let prediction := slope*delta
  ⟨id,arm,observed,0,prediction,prediction,prediction⟩

/-- Soerensen et al. 2014, PMID 24622806. One common control, two dairy
comparisons, and the same nominal 1,200 mg/day added calcium in each. -/
def suite : Benchmark.Suite :=
  ⟨"Dairy calcium","Change in fecal fat excretion","g/day","No change","Calcium slope",
    [row "Bendsen 2008" "high vs low calcium" calciumDifference excretionDifference],
    [row "Soerensen 2014" "cheese vs control" (1700-500) ((57-39)/10),
     row "Soerensen 2014" "milk vs control" (1700-500) ((52-39)/10)],
    "One fitted calcium contrast. Approximate menu targets. Shared control. No clinical conversion."⟩

end NutriForm.Validation.DairyBalance
