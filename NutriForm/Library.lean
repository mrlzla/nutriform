module

public import NutriForm.Evidence

/-! Draft transcriptions. The curated comparison is always first arm vs comparator.
Only published intervals for the actual contrast go into ci95. See docs/EVIDENCE.md. -/
@[expose] public section
namespace NutriForm.Evidence

def pm (design : Design) (id : Nat) (locator := "Abstract, Results") : Source :=
  ⟨design, s!"https://pubmed.ncbi.nlm.nih.gov/{id}/", locator⟩

def feeding : Source := pm .trialReview 27434027 "Results, HOMA-IR, Table 2 and accompanying text"
def swaps (first second : String) : Scope :=
  ⟨"Adults in randomized feeding trials", first, second, "pooled trial periods",
   "HOMA-IR, isocaloric exchange of 5% of energy", .percent⟩

def insulin : List Record := [
  ⟨"glucose-fructose", .insulin, pm .crossover 22933433,
    ⟨"9 healthy young men", "80 g/day glucose beverage", "80 g/day fructose beverage",
     "3 weeks each", "suppression of hepatic glucose production during clamp", .percentagePoints⟩,
    .subtract (703/10) (594/10), none, "Higher suppression here does not compare glucose with no sugar or with fat."⟩,
  ⟨"kanwu", .insulin, pm .trial 11317662,
    ⟨"162 healthy adults", "saturated-fat-rich diet", "monounsaturated-fat-rich diet",
     "3 months", "change in insulin sensitivity", .percentagePoints⟩,
    .subtract (-10) 2, none, "Isoenergetic comparison. Between-diet p = 0.05. Total fat intake may modify the result."⟩,
  ⟨"mufa-carb", .insulin, feeding, swaps "monounsaturated fat" "carbohydrate",
    .published (-24/10), some ⟨-46/10,-3/10⟩, "HOMA-IR is a surrogate."⟩,
  ⟨"pufa-carb", .insulin, feeding, swaps "polyunsaturated fat" "carbohydrate",
    .published (-34/10), some ⟨-59/10,-8/10⟩, "Carbohydrate is a broad category here."⟩,
  ⟨"pufa-sfa", .insulin, feeding, swaps "polyunsaturated fat" "saturated fat",
    .published (-41/10), some ⟨-64/10,-16/10⟩, "The review found no significant substitution effect on minimal-model insulin sensitivity."⟩]

def cochrane : Source :=
  ⟨.trialReview, "https://www.cochrane.org/evidence/CD011737_effect-cutting-down-saturated-fat-we-eat-our-risk-heart-disease",
   "Main results, 2020 review"⟩

def cvScope (endpoint : String) : Scope :=
  ⟨"Adults with or without CVD", "reduced saturated fat", "higher saturated fat or usual diet",
   "at least 24 months", endpoint, .riskRatio⟩

def cardiovascular : List Record := [
  ⟨"cv-events", .cardiovascular, cochrane, cvScope "combined cardiovascular events",
    .published (83/100), some ⟨70/100,98/100⟩, "12 trials. Replacements varied. Moderate certainty in this review."⟩,
  ⟨"cv-death", .cardiovascular, cochrane, cvScope "cardiovascular mortality",
    .published (95/100), some ⟨80/100,112/100⟩, "10 trials. Includes the null ratio."⟩,
  ⟨"mi-pufa", .cardiovascular, pm .trialReview 41397264 "Abstract, Data synthesis, replacement subgroup",
    ⟨"Adults with or without CVD", "polyunsaturated fat substitution", "saturated fat",
      "pooled trial periods", "nonfatal myocardial infarction", .riskRatio⟩,
    .published (75/100), some ⟨58/100,99/100⟩, "Subgroup finding. Absolute benefits depend on baseline risk. Reviews may overlap."⟩]

def nambour (endpoint : String) : Scope :=
  ⟨"Nambour residents", "daily SPF 15+ on specified sites", "no assigned daily use",
   "4.5 years", endpoint, .rateRatio⟩

def sunlight : List Record := [
  ⟨"scc-count", .sunlight, pm .trial 10475183 "Abstract, Findings",
    nambour "squamous-cell tumour incidence on treated sites",
    .published (61/100), some ⟨46/100,81/100⟩, "Counts tumours, including multiple tumours per person."⟩,
  ⟨"scc-first", .sunlight, pm .trial 10475183 "Abstract, Findings",
    nambour "first new squamous-cell carcinoma on treated sites",
    .published (88/100), some ⟨50/100,156/100⟩, "Counts people with a first event."⟩,
  ⟨"sun-d", .sunlight, pm .trial 40927943,
    ⟨"Australian adults aged 18–70", "routine SPF 50+ on forecast UV index ≥ 3 days",
      "discretionary use", "about 1 year", "difference in serum 25(OH)D change", .nmolL⟩,
    .published (-52/10), some ⟨-72/10,-32/10⟩, "Both groups increased on average. No safe duration follows."⟩]

def meatSwap (comparator : String) : Scope :=
  ⟨"US male health professionals", "nuts, legumes or soy (1 serving/day)", comparator,
    "1986–2016 cohort", "coronary heart disease", .hazardRatio⟩

def meat : List Record := [
  ⟨"meat-total", .meat, pm .cohort 33268459, meatSwap "total red meat (1 serving/day)",
   .published (86/100), some ⟨80/100,93/100⟩, "Adjusted substitution association."⟩,
  ⟨"meat-processed", .meat, pm .cohort 33268459, meatSwap "processed red meat (1 serving/day)",
   .published (83/100), some ⟨76/100,91/100⟩, "Same cohort. No random assignment."⟩,
  ⟨"meat-unprocessed", .meat, pm .cohort 33268459, meatSwap "unprocessed red meat (1 serving/day)",
   .published (87/100), some ⟨79/100,95/100⟩, "Same cohort. No random assignment."⟩]

def proteinTrial (id population protein : String) (a b : Rat) : Record :=
  ⟨id, .meat, pm .crossover 31161217 "Table 3, LDL cholesterol",
    ⟨population, protein, "nonmeat protein", "4 weeks each", "LDL cholesterol", .mmolL⟩,
    .subtract a b, none, "Means in the same saturated-fat stratum. No heart events measured here."⟩

def meatTrial : List Record := [
  proteinTrial "red-high" "61 high-SFA completers" "red meat" (264/100) (246/100),
  proteinTrial "white-high" "61 high-SFA completers" "white meat" (261/100) (246/100),
  proteinTrial "red-low" "52 low-SFA completers" "red meat" (235/100) (222/100),
  proteinTrial "white-low" "52 low-SFA completers" "white meat" (238/100) (222/100)]

def twins (endpoint : String) (scale : Scale) : Scope :=
  ⟨"22 identical twin pairs", "healthy vegan", "healthy omnivorous", "8 weeks", endpoint, scale⟩

def plants : List Record := [
  ⟨"twins-ldl", .plants, pm .trial 38032644, twins "LDL cholesterol change" .mgDL,
    .published (-139/10), some ⟨-253/10,-24/10⟩, "A biomarker over eight weeks."⟩,
  ⟨"twins-weight", .plants, pm .trial 38032644, twins "weight change" .kg,
    .published (-19/10), some ⟨-33/10,-6/10⟩, "Weight includes components other than fat."⟩]

def pounds (first second : String) : Scope :=
  ⟨"811 adults with overweight", first, second, "2 years", "body weight lost", .kg⟩

def macros : List Record := [
  ⟨"pounds-protein", .macros, pm .trial 19246357, pounds "25% protein target" "15% protein target",
    .subtract (36/10) 3, none, "These are intake targets. P > 0.20 for all three comparisons."⟩,
  ⟨"pounds-fat", .macros, pm .trial 19246357, pounds "40% fat target" "20% fat target",
    .subtract (33/10) (33/10), none, "Equal rounded means do not establish equivalence."⟩,
  ⟨"pounds-carb", .macros, pm .trial 19246357, pounds "35% carbohydrate target" "65% carbohydrate target",
    .subtract (34/10) (29/10), none, "The extreme diets differed on multiple targets."⟩,
  ⟨"dietfits", .macros, pm .trial 29466592,
    ⟨"609 adults with overweight or obesity", "healthy low-fat", "healthy low-carbohydrate",
     "12 months", "body weight change", .kg⟩,
    .published (7/10), some ⟨-2/10,16/10⟩, "Negative weight change means loss. Neither arm prescribes one universal macro ratio."⟩]

def ketoScope (endpoint : String) : Scope :=
  ⟨"33 completers with prediabetes or type 2 diabetes", "well-formulated ketogenic diet",
    "Mediterranean-plus", "12 weeks each", endpoint, .percentagePoints⟩

def ketoTG : Record :=
  ⟨"keto-tg", .keto, pm .crossover 35641199, ketoScope "triglyceride percent change",
    .subtract (-16) (-5), none, "Secondary outcome. Figure axis corrected in PMID 36349565."⟩

def ketoLDL : Record :=
  ⟨"keto-ldl", .keto, pm .crossover 35641199, ketoScope "LDL percent change",
    .subtract 10 (-5), none, "Secondary outcome in the same participants."⟩

def records : List Record :=
  insulin ++ cardiovascular ++ sunlight ++ meat ++ meatTrial ++ plants ++ macros ++ [ketoTG, ketoLDL]

def forTopic (t : Topic) : List Record := records.filter (fun r => decide (r.topic = t))

end NutriForm.Evidence
