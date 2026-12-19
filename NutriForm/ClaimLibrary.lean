module
public import NutriForm.ClaimEvaluation
public import NutriForm.Insulin.Context

/-! The additional reports used by the claim evaluator. A cohort identifier
    groups arms, follow-up reports and sensitivity analyses from the same people. -/
@[expose] public section
namespace NutriForm.ClaimEvaluation
open Evidence

def legacy : List Entry :=
  records.map fun r =>
    let group := match r.id with
      | "glucose-fructose" => "Aeberli"
      | "kanwu" => "KANWU"
      | "mufa-carb" | "pufa-carb" | "pufa-sfa" => "Imamura-review"
      | "cv-events" | "cv-death" => "Cochrane-review"
      | "mi-pufa" => "Risk-stratified-review"
      | "scc-count" | "scc-first" => "Nambour"
      | "sun-d" => "Sun-D"
      | "meat-total" | "meat-processed" | "meat-unprocessed" => "HPFS"
      | "red-high" | "white-high" | "red-low" | "white-low" => "APPROACH"
      | "twins-ldl" | "twins-weight" => "Twins"
      | "pounds-protein" | "pounds-fat" | "pounds-carb" => "POUNDS"
      | "dietfits" => "DIETFITS"
      | "keto-tg" | "keto-ldl" => "Keto-Med"
      | _ => ""
    let kind := match r.id with
      | "cv-events" | "cv-death" | "mi-pufa" | "scc-count" | "scc-first"
      | "meat-total" | "meat-processed" | "meat-unprocessed" => Outcome.event
      | "twins-weight" | "dietfits" | "pounds-fat" | "pounds-protein" | "pounds-carb" => .weight
      | _ => .marker
    ⟨r,kind,group⟩

def single (id : String) (topic : Topic) (study : String) (kind : Outcome) (source : Source)
    (scope : Scope) (value : Rat) (ci : Option Interval) (note : String) : Entry :=
  ⟨⟨id,topic,source,scope,.published value,ci,note⟩,kind,study⟩

def fasting (id study : String) (url : String) (population dose duration : String)
    (ratio : Rat) (note : String) : Entry :=
  single id .insulin study .marker ⟨.crossover,url,"Table 1, fasting insulin"⟩
    ⟨population,dose ++ " glucose beverage",dose ++ " fructose beverage",duration,
      "fasting insulin, glucose arm / fructose arm",.meanRatio⟩ ratio none note

def lifestyle (id study : String) (source : Source) (population comparator duration : String)
    (ratio : Rat) (note : String) : Entry :=
  single id .insulin study .event source
    ⟨population,"diet and activity program",comparator,duration,"incident type 2 diabetes",.rateRatio⟩
    ratio none note

def sunburn (id study : String) (source : Source) (group duration : String)
    (more50 more100 total : Nat) : Entry :=
  single id .sunlight study .skin source
    ⟨group,"SPF 50+ product","SPF 100+ product",duration,
      "net excess with worse sunburn on the SPF 50+ side",.percentagePoints⟩
    (100*((more50 : Rat)-more100)/total) none
    s!"Paired comparison. {more50} worse with SPF 50+, {more100} worse with SPF 100+, {total-more50-more100} tied. Product formulations differ."

def florida : Source := pm .trial 31542406 "Table 1, paired evaluation"

open Insulin.Context in
def metabolic : List Entry := [
  fasting "fasting-aeberli" "Aeberli" "https://pmc.ncbi.nlm.nih.gov/articles/PMC3526231/"
    "9 healthy men" "80 g/day" "3 weeks" (1054/1138)
    "105.4 / 113.8 pmol/L. The hepatic clamp used the same participants.",
  fasting "fasting-kuzma" "Kuzma-B" "https://pmc.ncbi.nlm.nih.gov/articles/PMC6395516/"
    "24 adults" "25% of energy requirement from" "8 days" (93/82)
    "9.3 / 8.2 µU/mL. The reported trend across all beverages differs from a pairwise comparison.",
  single "oj-restriction" .insulin "Ribeiro" .marker (pm .trial 28526377)
    ⟨"Adults with obesity","500 mL/day of orange juice with energy restriction",
      "energy restriction without orange juice","12 weeks","reported relative HOMA-IR reduction",.percent⟩
    (-33) none "P = 0.04. A calorie-restricted comparison with no juice cannot answer juice versus HFCS.",
  single "risck" .insulin "RISCK" .marker
    ⟨.trial,"https://pmc.ncbi.nlm.nih.gov/articles/PMC3594881/","Table 2, Si percent change"⟩
    ⟨"Adults at metabolic risk","high saturated fat, high GI","high monounsaturated fat, high GI",
     "24 weeks","change in insulin sensitivity",.percentagePoints⟩
    ((-41-21)/10) none "Table means −4.1% and +2.1%. Global five-group P = 0.13.",
  lifestyle "dps" "Finnish-DPS" ⟨.trial,"https://doi.org/10.1056/NEJM200105033441801","Results, absolute incidence"⟩
    "Finnish adults with impaired glucose tolerance" "control" "mean 3.2 years" (32/78)
    "Crude ratio of 32 and 78 cases per 1,000 person-years.",
  lifestyle "dpp" "DPP" (pm .trial 11832527) "US adults at high diabetes risk" "placebo" "mean 2.8 years"
    (48/110) "Crude ratio of 4.8 and 11.0 cases per 100 person-years.",
  lifestyle "da-qing" "Da-Qing" (pm .trial 7796655 "Abstract, six-year rates")
    "Da Qing adults with impaired glucose tolerance" "control clinics" "6 years" (96/157)
    "Clinic allocation. Crude ratio of 9.6 and 15.7 cases per 100 person-years. The package cannot isolate diet.",
  single "walk-dunstan" .insulin "Dunstan" .marker (pm .crossover 22374636)
    ⟨"19 adults with overweight or obesity","2 min light walking every 20 min","continuous sitting",
      "acute meal protocol","glucose incremental area",.meanRatio⟩ Breaks.fit.glucose none "5.2 / 6.9.",
  single "walk-dempsey" .insulin "Dempsey" .marker (pm .crossover 27208318)
    ⟨"24 adults with type 2 diabetes","3 min light walking every 30 min","continuous sitting",
      "acute meal protocol","glucose incremental area",.meanRatio⟩
    (Breaks.ratio Breaks.testLight Breaks.testSit).glucose none "14.8 / 24.2. Resistance breaks yielded 14.7.",
  single "sleep-donga" .insulin "Donga" .marker (pm .crossover 20371664)
    ⟨"9 healthy adults","4 hours in bed","8.5 hours in bed","one night",
     "endogenous glucose production during clamp",.meanRatio⟩ (44/36) none "4.4 / 3.6.",
  single "sleep-rao" .insulin "Rao" .marker (pm .crossover 25658017 "Table 2")
    ⟨"Healthy adults","4 hours in bed","8 hours in bed","five nights",
     "endogenous glucose production during clamp",.meanRatio⟩ Sleep.observed none
     "0.19 / 0.30. Peripheral sensitivity decreased 29%. Liver and peripheral measures can diverge."
]

def heartAndSun : List Entry := [
  single "oslo-chd" .cardiovascular "Oslo" .event
    ⟨.trial,"https://doi.org/10.1161/01.CIR.42.5.935","Eleven-year follow-up, coronary deaths"⟩
    ⟨"412 male myocardial infarction survivors","modified fat diet","control","11 years",
      "crude coronary death risk",.riskRatio⟩ (79/94) none
    "79/206 versus 94/206. Initial intervention lasted five years. Multiple foods changed.",
  single "sydney-chd" .cardiovascular "Sydney" .event
    ⟨.trial,"https://www.bmj.com/content/346/bmj.e8707","Results, coronary deaths"⟩
    ⟨"458 men after a coronary event","safflower oil and margarine intervention","usual diet",
      "median 39 months","crude coronary death risk",.riskRatio⟩ (163/101) none
    "Ratio of rounded percentages 16.3 / 10.1. The published hazard ratio is a different estimand.",
  single "sydney-hr" .cardiovascular "Sydney" .event
    ⟨.trial,"https://www.bmj.com/content/346/bmj.e8707","Results, time to coronary death"⟩
    ⟨"458 men after a coronary event","safflower oil and margarine intervention","usual diet",
      "median 39 months","coronary mortality hazard",.hazardRatio⟩ (174/100)
    (some ⟨104/100,292/100⟩) "Recovered data. Do not generalize this specific diet to all unsaturated fats.",
  sunburn "vail-spf" "Vail" (pm .trial 29291958) "199 mountain participants" "one day" 110 10 199,
  sunburn "beach-spf" "Florida" florida "54 beach participants assessed" "first day" 9 0 54,
  sunburn "beach-cumulative" "Florida" florida "55 beach participants" "up to five days" 31 4 55
]

def diets : List Entry := [
  single "swap-meat" .meat "SWAP-MEAT" .marker
    ⟨.crossover,"https://pmc.ncbi.nlm.nih.gov/articles/PMC7657338/","Table 4, phase means"⟩
    ⟨"36 adults","plant-based meat alternatives","animal meats","8 weeks each","LDL cholesterol",.mgDL⟩
    (-108/10) (some ⟨-173/10,-43/10⟩) "Different product formulations and nutrient profiles.",
  single "toh" .meat "Toh" .marker (pm .trial 38599522 "Table 4, displayed arm means")
    ⟨"82 analyzed adults at elevated diabetes risk","plant-based meat analogues","animal-based meats",
     "8 weeks","LDL cholesterol change",.mmolL⟩ ((348-360-(347-351))/100) none
    "From rounded arm means. Time by treatment P = 0.69.",
  single "food-1" .meat "FOOD-1" .marker
    ⟨.crossover,"https://doi.org/10.1038/s41598-026-41165-3","Table 2"⟩
    ⟨"41 adults","plant patties","red-meat patties","6 days each","LDL cholesterol",.mgDL⟩
    (-6) (some ⟨-10,-19/10⟩) "Short-term secondary endpoint.",
  single "vegan-diabetes" .plants "Barnard-diabetes" .marker
    ⟨.trial,"https://pmc.ncbi.nlm.nih.gov/articles/PMC2677007/","Table 3, last available values"⟩
    ⟨"99 adults with type 2 diabetes","low-fat vegan diet","conventional diabetes diet",
     "74 weeks","LDL cholesterol change",.mgDL⟩ (-41/10) (some ⟨-164/10,82/10⟩)
    "Medication changes matter. The pre-medication-change analysis was −10.1 mg/dL in the same trial.",
  single "vegan-habitual" .plants "Kahleova" .marker
    ⟨.trial,"https://jamanetwork.com/journals/jamanetworkopen/fullarticle/2773291","Table 2"⟩
    ⟨"244 adults with overweight","low-fat vegan diet","habitual diet",
     "16 weeks","LDL cholesterol change",.mmolL⟩ (-5/10) (some ⟨-8/10,-3/10⟩)
    "Energy intake also changed.",
  single "vegan-med" .plants "Barnard-Med" .marker (pm .crossover 33544066)
    ⟨"Adults with overweight and unchanged medications","low-fat vegan diet","Mediterranean diet",
     "16 weeks each","LDL cholesterol change",.mgDL⟩ (-148/10) (some ⟨-235/10,-62/10⟩)
    "Medication-stable analysis of a 62-person crossover study.",
  single "stern" .macros "Stern" .weight (pm .trial 15148064)
    ⟨"Adults with severe obesity","conventional low-fat target","low-carbohydrate target",
     "12 months","body weight change",.kg⟩ (19/10) (some ⟨-1,49/10⟩)
    "Sign reversed to express low-fat minus low-carbohydrate.",
  single "bazzano" .macros "Bazzano" .weight (pm .trial 25178568)
    ⟨"148 adults without diabetes or clinical cardiovascular disease","low-fat target","low-carbohydrate target",
     "12 months","body weight change",.kg⟩ (35/10) (some ⟨14/10,56/10⟩)
    "Sign reversed to express low-fat minus low-carbohydrate.",
  single "brinkworth" .keto "Brinkworth" .marker (pm .trial 19439458)
    ⟨"Adults with abdominal obesity and metabolic risk","4% carbohydrate target, high saturated fat","low-fat diet",
     "12 months","LDL cholesterol change",.mmolL⟩ (6/10) (some ⟨2/10,1⟩)
    "69 of 118 completed. Assignment does not establish sustained ketosis.",
  single "buren" .keto "Umea-LCHF" .marker (pm .crossover 33801247 "Table 2")
    ⟨"17 healthy young women completing both diets","ketogenic high-fat diet rich in saturated fat","control diet",
     "4 weeks each","LDL cholesterol treatment effect",.mmolL⟩ (182/100) (some ⟨124/100,239/100⟩)
    "Overlaps Sjödin in the ketone assay tests. No event outcome."
]

def library : List Entry := legacy ++ metabolic ++ heartAndSun ++ diets

def find? (id : String) := library.find? (·.record.id == id)

def validLibrary : Bool :=
  library.all Entry.valid &&
  (library.map (·.record.id)).eraseDups.length == library.length &&
  topics.all (fun t => (query library ⟨t.openComparison,.lower,.report,0,0⟩).isEmpty)

end NutriForm.ClaimEvaluation
