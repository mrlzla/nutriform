module
public import NutriForm.Validation.EstimateCheck
public import NutriForm.Statistics

/-! Compare exact means of the supplied per-study validation losses.
    No candidate or study with a missing or invalid loss may be dropped. -/
@[expose] public section
namespace NutriForm.Validation.StudySelection

def checkedMean (count : Nat) (losses : Array Float) : Option Rat := do
  guard (count > 0 && losses.size == count)
  let decoded ← losses.toList.mapM Sensitivity.binary64
  guard (decoded.all (fun v => decide (0 ≤ v)))
  let average := decoded.sum / (count : Rat)
  let _ ← EstimateCheck.value average (NutriForm.Statistics.mean losses)
  return average

/-- Fail the entire selection on an invalid score. Preserve the declared
    candidate order when the exact mean losses tie. -/
def choose {α : Type} (count : Nat) (losses : α → Array Float) (candidates : List α) :
    Option α := do
  let table := candidates.map fun x => (x,checkedMean count (losses x))
  guard (table.all fun x => x.2.isSome)
  let best ← table.minOn? fun x => x.2.getD 0
  return best.1

end NutriForm.Validation.StudySelection
