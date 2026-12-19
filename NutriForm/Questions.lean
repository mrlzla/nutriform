module

public import NutriForm.Library

@[expose] public section
namespace NutriForm.Evidence

def Topic.title : Topic → String
  | .insulin => "1. Glucose, fat type and insulin resistance"
  | .cardiovascular => "2. Saturated fat and cardiovascular outcomes"
  | .sunlight => "3. Sunlight, UV dose and sunscreen"
  | .meat => "4. Meat and its replacements"
  | .plants => "5. Plant-based diets"
  | .macros => "6. Optimal macronutrient intake"
  | .keto => "7. Ketogenic diets"

/-- One specific extrapolation to test for each topic. These are questions, never data. -/
def Topic.openComparison : Topic → Scope
  | .insulin => ⟨"Adults maintaining weight", "glucose (5% of energy)", "saturated fat (5% of energy)",
    "12 months", "clamp insulin sensitivity change", .percent⟩
  | .cardiovascular => { cvScope "cardiovascular mortality" with
      comparator := "refined starch", intervention := "saturated fat", duration := "10 years" }
  | .sunlight => ⟨"Adults", "10 minutes of midday sun daily", "5 minutes of midday sun daily",
    "10 years", "melanoma incidence", .riskRatio⟩
  | .meat => { meatSwap "unprocessed red meat (1 serving/day)" with
      intervention := "poultry (1 serving/day)", endpoint := "all-cause mortality" }
  | .plants => { twins "cardiovascular events" .riskRatio with duration := "10 years" }
  | .macros => { pounds "25% protein target" "15% protein target" with
      endpoint := "all-cause mortality", duration := "10 years", scale := .riskRatio }
  | .keto => { ketoScope "major cardiovascular events" with duration := "10 years", scale := .riskRatio }

/-- Editorial scope notes. Numerical comparisons are computed separately. -/
def Topic.limit : Topic → String
  | .insulin => "Glucose vs fructose, fat substitutions and insulin-resistance markers answer different questions. No single culprit follows."
  | .cardiovascular => "Check the replacement nutrient, baseline risk and whether the endpoint is an event or death."
  | .sunlight => "UV intensity changes dose at equal duration. SPF is not a time multiplier. These trials cannot prescribe minutes."
  | .meat => "The coronary outcomes are associations in one cohort. The randomized comparison measured LDL."
  | .plants => "An eight-week comparison of specific diets cannot establish lifelong adequacy or event rates."
  | .macros => "Weight change alone gives no universal optimum. The choice requires objectives and constraints. Try the macros command."
  | .keto => "Keto-Med reported no significant difference in HbA1c. The secondary lipid changes point in opposite directions."

def Scope.describe (s : Scope) : String :=
  s!"{s.intervention} vs {s.comparator} · {s.population} · {s.duration} · {s.endpoint}"

def Topic.matches (t : Topic) : List Record :=
  matching records ⟨t.openComparison, .displayed, t.openComparison.scale.nullValue⟩

end NutriForm.Evidence
