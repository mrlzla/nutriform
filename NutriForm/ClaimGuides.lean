module
public import NutriForm.ClaimLibrary
public import NutriForm.Validation.Registry
public import NutriForm.Validation.Beverage
public import NutriForm.Validation.Longitudinal

/-! Editorial summaries provide interpretation. Numerical evidence gates,
    model checks and held-out losses are computed independently at runtime. -/
@[expose] public section
namespace NutriForm.ClaimEvaluation
open Evidence Validation

def lower (id : String) : Probe := ⟨id,.lower⟩
def higher (id : String) : Probe := ⟨id,.higher⟩

def guide : Topic → Guide
  | .insulin => ⟨.insulin,
    "Neither glucose nor fat is a universal cause. A short crossover found stronger suppression of liver glucose production with glucose than with fructose. In feeding trials, replacing saturated fat with polyunsaturated fat improved fasting HOMA-IR on average. A separate insulin sensitivity measure was inconclusive.",
    [higher "glucose-fructose",lower "fasting-aeberli",lower "fasting-kuzma",lower "kanwu",
     lower "risck",lower "mufa-carb",lower "pufa-carb",lower "pufa-sfa",lower "oj-restriction",
     lower "walk-dunstan",lower "walk-dempsey",higher "sleep-donga",higher "sleep-rao",
     lower "dps",lower "dpp",lower "da-qing"],
    "Energy balance, assay and comparator matter. The long-term pure glucose versus saturated fat comparison remains open.",
    [("Orange juice versus HFCS","The juice pilot compared juice with sucrose. Both groups lost Matsuda sensitivity and the difference was inconclusive (P = 0.53). An orange juice trial under energy restriction found a different HOMA-IR result. Neither directly tested juice against HFCS."),
     ("Spikes and AUC","A sampled peak added little to AUC for later fasting resistance. A denser test grid reversed the small gain. Independent prediction of diabetes and cardiovascular events remains unresolved."),
     ("Movement and sleep","Brief walking and resistance breaks lowered acute glucose area. One night of sleep restriction and five nights gave opposite liver production ratios. Combined diet and activity programs reduced diabetes incidence in high-risk populations."),
     ("Processing and nutrients","Fiber, juice concentration, hesperidin, vitamins and food structure vary together. Matching sugar alone does not isolate a processing effect or identify a protective nutrient.") ]⟩
  | .cardiovascular => ⟨.cardiovascular,
    "Trials of reducing saturated fat found fewer combined cardiovascular events. The mortality comparison remains uncertain. Replacing saturated fat with polyunsaturated fat has more direct support for reducing nonfatal heart attacks than an unspecified reduction.",
    [lower "cv-events",lower "cv-death",lower "mi-pufa",lower "oslo-chd",lower "sydney-chd",lower "sydney-hr"],
    "No universal saturated-fat limit or individual event probability follows. The review and its included trials can overlap.",
    [("Replacement and absolute risk","A relative effect can coexist with low absolute risk. Apply risk ratios only to a compatible population, endpoint and time horizon. A low event rate in one high-fat population cannot identify the effect of replacing saturated fat."),
     ("Cholesterol and ApoB","LDL-C, ApoB exposure, plaque change, heart attacks and mortality are separate outcomes. An LDL-C change alone does not predict an individual's event risk."),
     ("Sunflower oil","High-oleic and linoleic-rich oils differ. Refining can lower some minor constituents. Repeated heating changes oxidation markers. The available assays do not estimate the cardiovascular effect of refining or establish a safe frying duration."),
     ("Historical timing","US cooking-oil availability continued rising after age-adjusted heart-disease mortality peaked. This challenges an oil-only explanation. Changes in case detection, survival, treatment and smoking also matter."),
     ("Ultra-processed foods","In a new NHANES analysis, accounting for processed foods did not reveal a consistent association between estimated seed oil and eight-year heart-disease mortality. Most oil was in labeled ultra-processed foods or hard-to-classify recipes. This cannot isolate oil used at home."),
     ("Diet composition","Randomized menus produced different calorie intakes. Even within ultra-processed diets, texture and eating speed mattered. The model tests sugar, sodium, fiber, selected drinks and processed meats. Emulsifier dose, trans fat and oil reuse remain unmeasured in the mortality cohort."),
     ("Processing mechanisms","The intake model adds texture to served energy density. Separate tests examine first courses, emulsifiers, intestinal markers and measured frying products. These endpoints cannot predict a heart attack. See diet validate upf."),
     ("Food structure","Hard cheese and butter can produce different short-term LDL-C responses at approximately matched fat. The dairy result cannot be applied to all saturated-fat sources.") ]⟩
  | .sunlight => ⟨.sunlight,
    "UVB contributes to vitamin D production. Excess UV damages skin and eyes. WHO recommends protection at UV index 3 or higher, including shade, clothing and broad-spectrum SPF 30 or higher on exposed skin.",
    [lower "scc-count",lower "scc-first",lower "sun-d",higher "vail-spf",higher "beach-spf",higher "beach-cumulative"],
    "There is no universal safe duration in minutes. UV intensity, skin response and protection vary. SPF cannot be multiplied by time to set a safe exposure.",
    [("Dose and protection","Ten minutes at UV index 3 corresponds to 45 J/m² on a reference surface and 120 J/m² at index 8. Reapply sunscreen at least every two hours and after swimming or sweating. Visible daylight and UV exposure are distinct."),
     ("Study endpoints","Daily sunscreen reduced the number of squamous-cell tumours in Nambour. The first-person incidence result was imprecise. Sun-D found a smaller rise in vitamin D with routine SPF 50+. These outcomes cannot be combined into a net health score.") ]⟩
  | .meat => ⟨.meat,
    "The type of meat and its replacement matter. Substituting nuts, legumes or soy for red meat was associated with lower coronary risk in men. Trials of plant-based substitutes show variable LDL-C changes. Processed meat also has established colorectal cancer risk.",
    [lower "meat-total",lower "meat-processed",lower "meat-unprocessed",
      higher "red-high",higher "red-low",higher "white-high",higher "white-low",
      lower "swap-meat",lower "toh",lower "food-1"],
    "A cohort association cannot establish the mortality effect of assigning a meat substitution. These LDL-C trials do not cover every meat or every replacement.",
    [("Processing","Cured meat, fresh meat, legumes and formulated plant patties are distinct exposures. The alternative products and their saturated fat and fiber contents vary."),
     ("Cancer evidence","IARC classifies processed meat as carcinogenic to humans based on colorectal cancer evidence. This qualitative hazard classification provides no personal absolute risk estimate.") ]⟩
  | .plants => ⟨.plants,
    "Specific vegan diets lowered LDL-C in several randomized comparisons. Effects differed across comparator diets, medication changes and energy intake. The trials do not establish that every plant-based diet is superior.",
    [lower "twins-ldl",lower "twins-weight",lower "vegan-diabetes",lower "vegan-habitual",lower "vegan-med"],
    "Short-term LDL-C or weight changes cannot settle lifelong event rates or dietary adequacy.",
    [("Nutrient adequacy","A vegan diet needs a reliable vitamin B12 source from fortified foods or supplements. Check the actual menu for protein, fiber, vitamins and minerals. Missing composition data must stay unknown."),
     ("Food quality","Whole grains and legumes, refined starches and meat analogues are different replacements. The label plant-based does not specify their amounts.") ]⟩
  | .macros => ⟨.macros,
    "No universal protein, fat and carbohydrate ratio emerged. Define the objective, energy intake, nutrient requirements and foods. For weight change, differences between assigned diets varied at 12 months and narrowed in some longer comparisons.",
    [higher "pounds-protein",higher "pounds-fat",higher "pounds-carb",higher "stern",higher "bazzano",higher "dietfits"],
    "An optimum needs an objective and constraints. A weight-loss comparison cannot optimize strength, nutrient adequacy and survival at once.",
    [("Reference ranges","US and Canadian adult acceptable ranges are 10–35% of energy from protein, 20–35% from fat and 45–65% from carbohydrate. They are population references. An actual split must total 100%."),
     ("Interpreting the signs","POUNDS reports kilograms lost. The 12-month forecast uses weight change, low-fat minus low-carbohydrate. A positive value there means more loss with low carbohydrate.") ]⟩
  | .keto => ⟨.keto,
    "Keto can lower triglycerides while raising LDL-C. Keto-Med found no clear HbA1c advantage over Mediterranean-plus at 12 weeks. Neither diet won on both lipid outcomes. The fat sources and the alternative diet matter.",
    [lower "keto-tg",higher "keto-ldl",higher "brinkworth",higher "buren"],
    "Ketosis and short-term improvements do not establish long-term cardiovascular safety. The trials cannot supply a personal risk estimate.",
    [("Diet composition","The calibrated LDL-C comparison concerns very-low-carbohydrate diets high in saturated fat. It cannot be applied unchanged to an unsaturated-fat-rich ketogenic menu."),
     ("Trade-off","Keto-Med reported triglyceride change 11 percentage points lower and LDL change 15 points higher. The existing keto command varies explicit weights and error budgets. It does not convert those preferences into disease risk.") ]⟩

def contextLinks : Topic → List (String × String)
  | .insulin => [("Juice pilot","https://pmc.ncbi.nlm.nih.gov/articles/PMC7996959/"),
      ("HFCS dose study","https://pmc.ncbi.nlm.nih.gov/articles/PMC9030734/"),
      ("Five-beverage comparison","https://pmc.ncbi.nlm.nih.gov/articles/PMC10780640/")]
  | .cardiovascular => [("Oil refining","https://pmc.ncbi.nlm.nih.gov/articles/PMC8839766/"),
      ("Frying conditions","https://pubmed.ncbi.nlm.nih.gov/22980810/"),
      ("Butter and sunflower oil","https://pubmed.ncbi.nlm.nih.gov/2333839/"),
      ("Dairy matrix","https://doi.org/10.3945/ajcn.116.150300"),
      ("PURE cohort","https://pubmed.ncbi.nlm.nih.gov/28864332/"),
      ("US food supply","https://www.govinfo.gov/content/pkg/GOVPUB-A-PURL-LPS25158/pdf/GOVPUB-A-PURL-LPS25158.pdf#page=19"),
      ("NCHS mortality","https://data.cdc.gov/d/6rkc-nb2q"),
      ("Omega-6 randomized trials","https://www.cochrane.org/evidence/CD011094_omega-6-fats-prevent-and-treat-heart-and-circulatory-diseases"),
      ("EPA food recipes","https://fcid.foodrisk.org/dbc/"),
      ("Food processing categories and CVD","https://pmc.ncbi.nlm.nih.gov/articles/PMC11403639/"),
      ("Feeding trial","https://pubmed.ncbi.nlm.nih.gov/31105044/"),
      ("Eating rate trial","https://pubmed.ncbi.nlm.nih.gov/41314613/"),
      ("Texture and density","https://doi.org/10.1002/oby.20075"),
      ("Carrageenan trial","https://doi.org/10.1186/s12916-024-03771-8"),
      ("Five emulsifiers","https://pubmed.ncbi.nlm.nih.gov/40816342/"),
      ("Fried food lipids","https://doi.org/10.3390/foods13152419")]
  | .sunlight => [("WHO health effects","https://www.who.int/news-room/questions-and-answers/item/radiation-the-known-health-effects-of-ultraviolet-radiation"),
      ("WHO protection","https://www.who.int/news-room/questions-and-answers/item/radiation-protecting-against-skin-cancer"),
      ("WHO UV index","https://www.who.int/news-room/questions-and-answers/item/radiation-the-ultraviolet-%28uv%29-index"),
      ("FDA SPF","https://www.fda.gov/about-fda/center-drug-evaluation-and-research-cder/sun-protection-factor-spf")]
  | .meat => [("IARC assessment","https://www.iarc.who.int/wp-content/uploads/2018/11/Monographs-QA_Vol114.pdf")]
  | .plants => [("Vitamin B12","https://ods.od.nih.gov/factsheets/VitaminB12-HealthProfessional/")]
  | .macros => [("National Academies reference ranges","https://www.nationalacademies.org/read/27957/chapter/5")]
  | .keto => [("Keto-Med","https://pubmed.ncbi.nlm.nih.gov/35641199/"),
      ("Figure correction","https://doi.org/10.1093/ajcn/nqac279")]

def probeFor (a : Entry) : Option Probe :=
  (guide a.record.topic).probes.find? (·.id == a.record.id)

def covered : Bool :=
  let ids := topics.flatMap fun t => (guide t).probes.map (·.id)
  validLibrary && ids.length == library.length && ids.eraseDups.length == ids.length &&
  library.all (fun a => (probeFor a).isSome) && topics.all (fun t => (guide t).topic == t)

def absolute (a : Entry) (perThousand : Rat) : Option Interval := do
  guard (a.valid && a.outcome == .event && a.record.scope.scale == .riskRatio &&
    a.record.source.design != .cohort && 0 ≤ perThousand && perThousand ≤ 1000)
  let ci ← a.record.ci95
  guard (ci.upper*perThousand ≤ 1000)
  return ⟨perThousand*(1-ci.upper),perThousand*(1-ci.lower)⟩

/-- Auxiliary model comparisons stay separate from the independent evidence
    transfer test and do not award clinical conclusions. -/
def modelSuites (t : Topic) : Option (List Benchmark.Suite) := do
  match t with
  | .insulin => return [Adipose.suite "Liver fat change" "percentage points" Insulin.Adipose.Gain.liverPP,
      Registry.hfcs,← Registry.juice]
  | .cardiovascular => return [Cholesterol.suite,← DairyMatrix.benchmark "constant" DairyMatrix.fittedConstant,
      Oxidation.suite,Oxidation.anisidineSuite]
  | .macros => return [Protein.contrastSuite,Protein.nitrogenBalanceSuite]
  | .keto => return [Registry.twoLevel]
  | _ => return []

def beverageRange : Option Interval := do
  let l ← Beverage.fitLine Beverage.train
  let ds := Beverage.hypotheses.map fun h => Beverage.orange l h - Beverage.sugar l h
  let first ← ds.head?
  return ⟨ds.foldl min first,ds.foldl max first⟩

end NutriForm.ClaimEvaluation
