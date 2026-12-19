module
public import NutriForm.Validation.Benchmark

/-! Calories eaten under randomized diet assignment. These trial packages
    cannot identify a causal effect of any particular ingredient. -/
@[expose] public section
namespace NutriForm.Validation.ProcessingTrials

/-- PMID 31105044. Difference in observed energy intake, kcal/d. -/
def hall : Rat := 508

def trial (study : String) (measured : Rat) : Benchmark.Row :=
  ⟨study,"UPF minus comparison diet",measured,0,hall,hall,hall⟩

/-- PMID 39267249 (Hamano) and 40760353 (UPDATE). The latter gives a
    self-reported minimally processed minus UPF contrast, reversed here. -/
def intake : Benchmark.Suite :=
  ⟨"Food processing","Ad libitum energy intake","kcal/day","No difference",
   "Hall mean contrast",[trial "Hall 2019" hall],
   [trial "Hamano 2024" 813.5,trial "UPDATE 2025" 327.3],
   "Different menus, trial lengths and measurement methods. UPDATE relies on self-report."⟩

/-- Separate within-UPF texture/eating-rate experiment, PMID 41314613.
    Both diets were ultra-processed, so keep it outside the UPF category fit. -/
def slowerMinusFaster : Rat := -369

end NutriForm.Validation.ProcessingTrials
