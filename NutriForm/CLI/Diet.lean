module
public import NutriForm.Paths
public import NutriForm.Validation.StudyFolds
public import NutriForm.Food.Plans
public import NutriForm.CLI.Pathways
public import NutriForm.CLI.Vascular
public import NutriForm.Validation.PressureTrials
public import NutriForm.CLI.VascularRisk
public import NutriForm.CLI.SerialPlaque
public import NutriForm.CLI.Artery
public import NutriForm.CLI.Kinetics
public import NutriForm.CLI.Forecast
public import NutriForm.CLI.OilContext
public import NutriForm.CLI.UPF
public import NutriForm.CLI.ProcessingHealth
public import NutriForm.CLI.Adaptation
public import NutriForm.CLI.LongitudinalPanel
public import NutriForm.Validation.LongRisk

@[expose] public section
namespace CLI.Diet
open NutriForm NutriForm.Food.Plans NutriForm.Validation NutriForm.Insulin
open IR (fmt)
open IR.Pathways (precise)

def help := "nutriform diet validate [details|csv|rows|folds]\n" ++
  "nutriform diet validate feeding-panel\n" ++
  "nutriform diet validate long-risk\n" ++
  CLI.LongitudinalPanel.help ++ "\n" ++
  CLI.Adaptation.help ++ "\n" ++
  CLI.ProcessingHealth.help ++ "\n" ++
  CLI.UPF.help ++ "\n" ++
  CLI.OilContext.help ++ "\n" ++
  CLI.Forecast.help ++ "\n" ++
  CLI.Kinetics.help ++ "\n" ++
  CLI.Artery.help ++ "\n" ++
  SerialPlaque.help ++ "\n" ++
  "nutriform diet validate pressure\n" ++
  "nutriform diet validate risk [NHANES_TSV]\n" ++
  "nutriform diet cholesterol | oils [GRAMS]\n" ++
  "nutriform diet optimize [KCAL MIN_PROTEIN_G MIN_FIBER_G MAX_SFA_PCT [MIN_B12_MCG]] [--file PATH]\n" ++
  "nutriform diet list [KCAL] [--file PATH]\n" ++
  "nutriform diet show NAME KCAL KG [--file PATH]\n" ++
  "nutriform diet compare REFERENCE CANDIDATE KCAL LDL_MMOL_L [--file PATH]\n" ++
  "nutriform diet simulate NAME KCAL DAYS SURPLUS_KCAL [KETONE_FRACTION GNG_FRACTION [SPARE_KCAL]] [--file PATH]\n" ++
  "nutriform diet whey GRAMS_PER_MEAL\n" ++
  "Custom file lines: NAME usID=GRAMS usID=GRAMS ... (edible portion, one day).\n" ++ Vascular.help

def invalid : IO UInt32 := do IO.eprintln help; return 2
def error (msg : String) : IO UInt32 := do IO.eprintln msg; return 1
def quoted (s : String) := "\"" ++ s.replace "\"" "\"\"" ++ "\""
def csv (xs : List String) := String.intercalate "," (xs.map quoted)
def cells (xs : List Rat) := String.intercalate " | " (xs.map precise)

def folds : IO UInt32 := do
  let some groups := StudyFolds.results () | error "Cannot fit all diet study folds. Check the remaining training arms and endpoint variation after each study exclusion."
  IO.println "Leave one complete study out per fit. All rows included. LDL bounds refit the tracer slope at ±25%."
  IO.println "Outcome | excluded study | unit | baseline MAE | model MAE | lower | upper"
  for (name,unit,rs) in groups do
    for id in Benchmark.studies rs ++ ["all studies"] do
      let subset := if id == "all studies" then rs else rs.filter (·.study == id)
      let some s := Benchmark.score subset | do
        IO.eprintln s!"Cannot score {name} for {id} ({unit})."
        return 1
      IO.println s!"{name} | {id} | {unit} | {cells [s.baseline,s.model,s.lower,s.upper]}"
  IO.println "Nitrogen folds include out-of-range extrapolation. These are stress tests."
  return 0

def validate (args : List String) : IO UInt32 := do
  if args == ["folds"] then return ← folds
  if ![[],["details"],["csv"],["rows"]].contains args then return ← invalid
  let some all := Registry.suites () | error "Cannot assemble the diet benchmarks. Each registered endpoint needs a unique identifier, disjoint training and held-out studies, and complete comparison rows."
  let raw := args == ["rows"]
  let tabular := args == ["csv"]
  if raw then
    IO.println "module,endpoint,unit,split,study,arm,observed,baseline,model,low,high,baseline_error,model_error"
  else if tabular then
    IO.println "module,endpoint,unit,baseline_name,model_name,training_studies,test_studies,test_rows,studies_improved,training_baseline_mae,training_model_mae,baseline_mae,model_mae,low_mae,high_mae,comparison,assumptions"
  else
    IO.println "Study-weighted MAE. Compare models within each endpoint. Repeated cohorts do not give independent replications."
    IO.println "Endpoint | unit | train baseline | train model | test baseline | test model | wins/studies | test result"
  for s in all do
    let some (a,b) := Benchmark.assess s | do
      IO.eprintln s!"Cannot score the diet benchmark for {s.name}."
      return 1
    let title := [s.name,s.endpoint,s.unit]
    let scores := [a.baseline,a.model,b.baseline,b.model,b.lower,b.upper]
    let conclusion := Registry.conclusion s b
    if raw then
      for (split,rs) in [("train",s.train),("test",s.test)] do
        for r in rs do
          IO.println (csv (title ++ [split,r.study,r.arm] ++
            [r.observed,r.baseline,r.predicted,r.low,r.high,r.baseError,r.error].map precise))
    else if tabular then
      IO.println (csv (title ++ [s.baselineName,s.mechanismName] ++
        [a.nStudies,b.nStudies,b.nRows,b.wins].map toString ++ scores.map precise ++
        [conclusion,s.assumptions]))
    else
      IO.println s!"{s.name} · {s.endpoint} | {s.unit} | {cells (scores.take 4)} | {b.wins}/{b.nStudies} | {conclusion}"
      if args == ["details"] then
        IO.println s!"  {s.baselineName} → {s.mechanismName}. {s.assumptions}"
        IO.println s!"  Test error envelope {precise b.lower} to {precise b.upper}. Observed | baseline | prediction"
        for r in s.test do IO.println s!"  {r.study} · {r.arm} | {cells [r.observed,r.baseline,r.predicted]}"
  return 0

def opt (x : Option Rat) := x.elim "unknown" fmt

def describe (p : Plan) : String :=
  let m := p.diet.macros
  let tag := if p.partiallyHydrogenated then " (partially hydrogenated)" else ""
  s!"{p.name}{tag} | {fmt m.protein} | {fmt m.fat} | {fmt m.carbohydrate} | {fmt p.fiber} | {fmt p.sfaPct} | {opt p.b12}"

def columnNames := "Menu | protein g | fat g | available carbs g | fiber g | SFA % energy | B12 µg"

def choosePlans (rs : List Plan) (limits : Limits) : IO UInt32 := do
  if !limits.valid then return ← invalid
  let valid := rs.filter (feasible limits)
  let best := frontier limits rs
  IO.println s!"{rs.length} alternatives, {valid.length} feasible, {best.length} undominated."
  IO.println "Maximize protein and fiber, minimize saturated-fat share. These are composition preferences only."
  IO.println "Sunflower = linoleic. High-oleic = a different sunflower oil. Refining, repeated heating and trans fat are unscored."
  if best.isEmpty then return ← error "No feasible menu. No constraints were relaxed."
  IO.println columnNames
  for p in best do IO.println (describe p)
  return 0

def showPlan (p : Plan) (kg : Rat) : IO UInt32 := do
  if kg ≤ 0 then return ← invalid
  IO.println columnNames
  IO.println (describe p)
  IO.println s!"Calcium {opt p.calcium} mg, iron {opt p.iron} mg, sodium {opt p.sodium} mg. Includes only the listed ingredients."
  for (id,g) in p.portions do
    let some profile ← Food.lookup id | do
      IO.eprintln s!"Cannot read food {id} from the catalog to show the planned portion."
      return 1
    IO.println s!"  {id}  {fmt g} g  {profile.title}"
  let m := p.diet.macros
  let n := NutriForm.Protein.dailyNitrogenBalance (m.protein/kg)
  IO.println s!"Protein {precise (m.protein/kg)} g/kg/day. Apparent N balance {n.elim "outside calibration range" (fun x => fmt x ++ " mg N/kg/day")}."
  let k := Insulin.Ketones.forecast m.carbohydrate p.kcal
  IO.println s!"Fasting BHB scenario {precise k.bhbMmolL} mmol/L ({precise k.bhbLowMmolL} to {precise k.bhbHighMmolL})."
  IO.println s!"Glucagon {fmt k.glucagonPgMl} pg/mL. Gluconeogenesis {fmt k.gluconeogenesisUmolKgMin} µmol/kg/min."
  IO.println "Study-specific readouts. Nitrogen balance and glucagon lost to their simple baselines."
  return 0

def relation (a b : Plan) : String :=
  if dominates a b then s!"{a.name} dominates on the three composition objectives."
  else if dominates b a then s!"{b.name} dominates on the three composition objectives."
  else "Neither menu dominates the other on the three composition objectives."

def comparePlans (a b : Plan) (ldl : Rat) : IO UInt32 := do
  if ldl ≤ 0 then return ← invalid
  IO.println columnNames
  IO.println (describe a)
  IO.println (describe b)
  IO.println (relation a b)
  let k := fun (p : Plan) => Insulin.Ketones.forecast p.diet.macros.carbohydrate p.kcal
  let lo := (k b).bhbLowMmolL - (k a).bhbHighMmolL
  let hi := (k b).bhbHighMmolL - (k a).bhbLowMmolL
  IO.println s!"Candidate minus reference modeled BHB (mmol/L) {precise ((k b).bhbMmolL - (k a).bhbMmolL)}. Outer bounds {precise lo} to {precise hi}."
  match exchange a b ldl with
  | none =>
    if a.partiallyHydrogenated || b.partiallyHydrogenated then
      IO.println "LDL-C unavailable. Partially hydrogenated oil requires separate trans-fat data."
    else IO.println "LDL-C unavailable. The menus do not meet the matched fat-exchange conditions."
  | some f =>
    IO.println s!"Fat-class LDL-C scenario {precise ldl} → {precise f.ldlC} mmol/L. Change {precise f.change}, ±25% effect scenario {precise f.lowChange} to {precise f.highChange}."
    IO.println "Inputs omit dietary cholesterol, food matrix, refining and heating history. The range excludes these uncertainties."
    if let some rates := Insulin.Cholesterol.ratesFor a.shares b.shares then
      let init := Insulin.Cholesterol.steadyPools Insulin.Cholesterol.referenceRates
      let some next := WholeDiet.particles rates init | do
        IO.eprintln "Cannot calculate the six-hour ApoB particle response for this diet."
        return 1
      IO.println s!"Illustrative LDL apoB pool at 6 h {precise next.ldl} × reference. Equilibrium is tied to LDL-C by assumption."
    else IO.println "No feasible apoB routing for these inputs."
  IO.println "Conditional scenarios only. No ranking of event risk or overall health."
  return 0

def simulate (p : Plan) (days : Nat) (surplus ket gng : Rat) (space : Option Rat) : IO UInt32 := do
  if days == 0 || space.any (· < 0) then return ← invalid
  let d := p.diet
  let share := (Insulin.Adipose.visceralShare .palm + Insulin.Adipose.visceralShare .sunflower)/2
  let start : WholeDiet.State := {}
  let depot := Insulin.Adipose.Settings.mk share (space.map (start.fat.other + ·)) (1/2)
  let options : WholeDiet.Scenario :=
    {demandDaily := d.macros.energy-surplus, depot, fatToKetones := ket, aminoToGlucose := gng}
  if !options.valid then return ← invalid
  if !d.valid then return ← error "Incompatible measured fat totals for this simulation."
  IO.println s!"{p.name} · catalog {fmt p.kcal} kcal/day. 4/9/4 ledger {fmt d.macros.energy} kcal/day, demand {fmt options.demandDaily}."
  IO.println "Illustrative equal feedings, neutral protein retention. Fat routing and capacity are assumptions."
  IO.println "Day | visceral Δ kcal | liver Δ % | mobilized kcal | redirected kcal | ketone oxidation kcal | GNG kcal | N out g | residual kcal"
  let mut s := start
  for i in [:days] do
    let mut mobilized : Rat := 0
    let mut extra : Rat := 0
    let mut used : Rat := 0
    let mut formed : Rat := 0
    let opening := s
    for _ in [:4] do
      let some result := WholeDiet.step options s d | do
        return ← error s!"Infeasible demand or substrate state on day {i+1}."
      s := result.state
      mobilized := mobilized + result.adipose.mobilized
      extra := extra + result.adipose.redirected
      used := used + result.routed.ketoneOxidationKcal
      formed := formed + result.routed.pools.glucoseKcal
    let row := [s.fat.visceral-start.fat.visceral,Feeding.liverChange s.fat.body.lipid,mobilized,
      extra,used,formed,s.nitrogen.excreted-opening.nitrogen.excreted,s.total-opening.total-surplus]
    IO.println s!"{i+1} | {cells row}"
  return 0

def menu (args : List String) (file : Option String) : IO UInt32 := do
  match args with
  | ["optimize"] =>
    IO.println "Illustrative limits only. 2000 kcal, ≥80 g protein, ≥25 g fiber, ≤10% SFA, no B12 floor."
    choosePlans (← load file 2000) ⟨80,25,10,0⟩
  | "optimize" :: options =>
    let some numbers := options.mapM parseRat | invalid
    let [k,p,f,s,b] := (if numbers.length == 4 then numbers ++ [0] else numbers) | invalid
    if k ≤ 0 then return ← invalid
    IO.println s!"Catalog energy target {fmt k} kcal/day. Limits: ≥{fmt p} g protein, ≥{fmt f} g fiber, ≤{fmt s}% SFA, ≥{fmt b} µg B12."
    choosePlans (← load file k) ⟨p,f,s,b⟩
  | ["list"] | ["list",_] =>
    let some k := parseRat (args[1]?.getD "2000") | invalid
    if k ≤ 0 then return ← invalid
    IO.println columnNames
    for p in ← load file k do IO.println (describe p)
    return 0
  | ["show",name,target,weight] =>
    let some [k,kg] := [target,weight].mapM parseRat | invalid
    let some p := (← load file k).find? (·.name == name) | error "Unknown menu. Use diet list."
    showPlan p kg
  | ["compare",a,b,target,ldl] =>
    let some [k,x] := [target,ldl].mapM parseRat | invalid
    let rs ← load file k
    let some first := rs.find? (·.name == a) | error "Unknown reference menu. Run nutriform diet list with the same menu file."
    let some second := rs.find? (·.name == b) | error "Unknown candidate menu. Run nutriform diet list with the same menu file."
    comparePlans first second x
  | "simulate" :: name :: target :: duration :: surplus :: opts =>
    let some n := duration.toNat? | invalid
    let some [k,e] := [target,surplus].mapM parseRat | invalid
    let some values := opts.mapM parseRat | invalid
    let some (a,b,c) := (match values with
      | [] => some (0,0,none)
      | [a,b] => some (a,b,none)
      | [a,b,c] => some (a,b,some c)
      | _ => none) | invalid
    let some p := (← load file k).find? (·.name == name) | error "Unknown menu. Run nutriform diet list with the same menu file."
    simulate p n e a b c
  | _ => invalid

def main (args : List String) : IO UInt32 := do
  match args with
  | ["--help"] => IO.println help; return 0
  | "validate" :: "longitudinal-panel" :: opts => CLI.LongitudinalPanel.run opts
  | "compartments" :: opts => CLI.LongitudinalPanel.compartments opts
  | ["validate","long-risk"] => LongRisk.run
  | ["validate","feeding-panel"] => CLI.FeedingPanel.run
  | "validate" :: "adaptation" :: opts => CLI.Adaptation.validate opts
  | "adapt" :: opts => CLI.Adaptation.run opts
  | "validate" :: "upf-health" :: opts => CLI.ProcessingHealth.validate opts
  | "upf" :: "pathway" :: opts => CLI.ProcessingHealth.pathway opts
  | "validate" :: "upf" :: opts => CLI.UPF.validate opts
  | "upf" :: opts => CLI.UPF.run opts
  | "validate" :: "oil-context" :: opts => CLI.OilContext.run opts
  | "validate" :: "uncertainty" :: opts => CLI.Forecast.report opts
  | "validate" :: "kinetics" :: opts => CLI.Kinetics.report opts
  | "validate" :: "artery" :: opts => CLI.Artery.report opts
  | "artery" :: opts => CLI.Artery.scenario opts
  | "validate" :: "serial-plaque" :: opts => SerialPlaque.run opts
  | ["validate","pressure"] => do
    let some lines := PressureTrials.results | do
      IO.eprintln "Cannot score the held-out blood-pressure trials."
      return 1
    for line in lines do IO.println line
    return 0
  | ["validate","risk"] => do VascularRisk.run (← NutriForm.Paths.data "build/nhanes/vascular.tsv")
  | ["validate","risk",path] => VascularRisk.run path
  | ["validate","vascular"] => Vascular.report
  | "apob" :: readings => Vascular.exposure readings
  | "plaque" :: params => Vascular.plaque params
  | ["dairy",dose] => Vascular.dairy dose
  | "calcium" :: params => Vascular.calcium params
  | "heat" :: params => Vascular.heating params
  | "anisidine" :: params => Vascular.anisidine params
  | ["oils"] => Food.Sunflower.report 25
  | ["oils",amount] =>
    let some g := parseRat amount | invalid
    Food.Sunflower.report g
  | ["cholesterol"] =>
    IO.println Validation.Cholesterol.summary
    for (name,result) in [("Rotate original three",StudyFolds.lipidRotation false),
        ("Rotate all four",StudyFolds.lipidRotation true),
        ("Use achieved SFA differences with planned replacement ratios",StudyFolds.achievedSensitivity)] do
      let some s := result | return ← error s!"LDL sensitivity check could not score '{name}'. Check the tracer slope and recorded saturated-fat exchanges."
      IO.println s!"{name}, simple / detailed MAE (points): {precise s.baseline} / {precise s.model}."
    IO.println "For matched hard-cheese vs butter fat, use diet dairy GRAMS. That comparison is separate from the fat-class model."
    IO.println s!"Observed LDL-C, butter {fmt Validation.Cholesterol.butterLDL}, cheese {fmt Validation.Cholesterol.cheeseLDL} mmol/L."
    IO.println "Measured apoB associations do not provide event probabilities for these diets."
    return 0
  | "validate" :: opts => validate opts
  | ["whey",dose] =>
    let some g := parseRat dose | invalid
    let some y := NutriForm.Protein.mealFSR g | error "Whey calibration spans 0 to 40 grams per meal."
    IO.println s!"Acute whey scenario {precise y} %/h myofibrillar FSR. Absolute prediction lost to the training mean."
    return 0
  | _ =>
    try
      match args.reverse with
      | path :: "--file" :: rest => menu rest.reverse (some path)
      | _ => menu args none
    catch err => error (toString err)

end CLI.Diet
