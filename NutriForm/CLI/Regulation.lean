module
public import NutriForm.Validation.Feedback
public import NutriForm.Validation.KineticTransfer
public import NutriForm.CLI.Meals

@[expose] public section
namespace CLI.IR.RegulationReport
open NutriForm NutriForm.Validation Insulin.Regulation Insulin.Exposure Pathways

def usage := "nutriform ir curve mg|mmol LEVEL 0=GLUCOSE MIN=GLUCOSE ...\n" ++
  "nutriform ir validate regulation [curves|clock|hormones|satiety|csv|samples]\n" ++
  "nutriform ir regulate PRODUCT GRAMS_PER_DAY DAYS PRELOAD_MIN [energy|glp|ghrelin|combined] [flat|aligned|inverted]"

def invalid : IO UInt32 := do IO.eprintln usage; return 2

def curve (args : List String) : IO UInt32 := do
  let unit :: threshold :: data := args | invalid
  let some u := (match unit with
    | "mg" => some "mg/dL" | "mmol" => some "mmol/L" | _ => none) | invalid
  let some level := parseRat threshold | invalid
  let some xs := data.mapM (fun token => do
    let [t,v] := token.splitOn "=" | none
    return Sample.mk (← parseRat t) (← parseRat v)) | invalid
  let some r := analyze xs level | do
    IO.eprintln "Supply at least two nonnegative measurements, starting at minute 0 in increasing time order, and a nonnegative reference level."
    return 2
  IO.println s!"Window {fmt r.last.minute} min. Baseline {fmt r.baseline} {u}."
  IO.println s!"Sampled peak {fmt r.peak} {u} at {fmt r.peakMinute} min. Rise {fmt r.rise}, final change {fmt r.endChange} {u}."
  IO.println s!"AUC ({u} × min) total {fmt r.total}, signed incremental {fmt r.net}, positive incremental {fmt r.positive}."
  IO.println s!"Time above {fmt level} {u} is {fmt r.minutesAbove} min by linear interpolation. The chosen level is descriptive."
  return 0

def excursionReport (_ : Unit) : Option String := do
  let scores ← Excursions.scores ()
  let lines := scores.map fun r =>
    s!"{r.rule.label} | {r.training}/{r.testing} | {fmt r.internal} | {fmt r.external}"
  let diffs ← Excursions.personDifferences
  let ds ← Excursions.doseDifferences
  let omissions ← Excursions.omissionDifferences
  let h ← omissions.head?
  return String.intercalate "\n" ([
    "Meyer-Gerspach. Estimate simultaneous 0–120 min signed insulin iAUC (µU·min/mL).",
    "Feature | curves train/test | leave-one-person-out MAE | second cohort MAE"
    ] ++ lines ++ [
    "Last two rows require complete active GLP-1 measurements.",
    s!"Positive area beats peak for {(diffs.filter (· > 0)).length}/{diffs.length} excluded people.",
    "Peak MAE minus positive-area MAE at 10 / 25 / 75 g: " ++ String.intercalate " / " (ds.map fmt),
    s!"Omit one excluded person: overall difference {fmt (omissions.foldl min h)} to {fmt (omissions.foldl max h)}.",
    "These are concurrent response estimates. There are no clinical events in these data."])

def hormoneReport : Option String := do
  let lines ← ["GLP-1","GIP","ghrelin","insulin from GIP"].mapM fun name =>
    MealReport.table name (Feedback.hormoneTests.filter (·.suite == name))
  return String.intercalate "\n" ([
    "Yau, first-hour signed hormone iAUC (pg·min/mL), two held arms in the same seven men.",
    "Hormone baseline is water. The insulin baseline interpolates the two pure sugars."
    ] ++ lines)

def clockReport : Option String := do
  let lines ← ["healthy","type 1 diabetes"].mapM fun name =>
    MealReport.table name (Feedback.clockTests.filter (·.suite == name))
  return String.intercalate "\n" ([
    "Qian sensitivity model, scaled to each excluded cohort's measured breakfast index.",
    "SI in 10⁻⁴ dL/kg/min per µU/mL. Dinner is 0.746 × breakfast. Lunch interpolates."
    ] ++ lines ++ ["Misalignment and pancreatic feedback are separate scenarios. No dosing inference."])

def satietyReport : Option String := do
  let groups ← Feedback.mealTests
  let lines ← groups.mapM fun (label,rs) => do
    let scores ← ["Robayo","Monsivais","Lausanne"].mapM fun study => do
      let (_,b) ← Meals.mae (rs.filter (·.study == study))
      return fmt b
    return label ++ " | " ++ String.intercalate " | " scores
  let noCarry ← Feedback.tests .energy false
  let some last := noCarry.getLast? | none
  let main ← Feedback.tests .energy
  let some final := main.getLast? | none
  return String.intercalate "\n" ([
    "Excluded meal-size MAE, kcal. Columns are studies, not independent beverage replicates.",
    "Model | Robayo (OJ and orange drink) | Monsivais (HFCS 42/55 and sucrose) | Lausanne (two drinks)"
    ] ++ lines ++ [
    s!"Lausanne observed {fmt final.observed}. Energy model without carry {fmt last.predicted}, with carry {fmt final.predicted}.",
    "Hormone pathways are sensitivity assumptions. The two compensation anchors fit all paths."])

def samples (_ : Unit) : Option String := do
  let mut lines := ["person,dose_g,g0,g15,g30,g45,g60,g90,g120,peak,rise,tpeak,total,net,positive,above_baseline_min,insulin_net,active_glp1_net"]
  for raw in Challenges.records do
    let some g := raw.glucose | continue
    let xs ← Excursions.series g
    let first ← xs.head?
    let r ← analyze xs first.value
    let read := fun (panel : Option (List Nat)) => do
      let some ys := panel | return ""
      return precise (← analyze (← Excursions.series ys) 0).net
    let data := [toString raw.person,toString raw.dose] ++ xs.map (precise ·.value) ++
      [r.peak,r.rise,r.peakMinute,r.total,r.net,r.positive,r.minutesAbove].map precise ++
      [← read raw.insulin,← read raw.activeGLP]
    lines := String.intercalate "," data :: lines
  return String.intercalate "\n" lines.reverse

def csv : Option String := do
  let rows := Feedback.hormoneTests ++ Feedback.clockTests ++ (← Feedback.mealTests).flatMap Prod.snd
  return String.intercalate "\n" (["suite,study,arm,unit,observed,baseline,prediction,baseline_error,error"] ++
    rows.map MealReport.csvRow)

def report (args : List String) : IO UInt32 := do
  if ![[],["csv"],["samples"],["curves"],["hormones"],["satiety"],["clock"]].contains args then
    return ← invalid
  let reports : List (String × (Unit → Option String) × String) := [
    ("curves", fun () => excursionReport (), "Check glucose and insulin measurements on the 0–120 minute grid."),
    ("hormones", fun () => hormoneReport, "Check Yau hormone measurements for both held-out arms."),
    ("satiety", fun () => satietyReport, "Check the compensation anchors and measured preload meals."),
    ("clock", fun () => clockReport, "Check Qian sensitivity indices and the held-out breakfast references.")]
  let selected : List (String × (Unit → Option String) × String) := match args with
    | ["samples"] => [("samples", fun () => samples (), "Check measurements on the 0–120 minute challenge grid.")]
    | ["csv"] => [("csv", fun () => csv, "Check the hormone, clock and satiety comparisons.")]
    | [name] => reports.filter (fun (key,_,_) => key == name)
    | _ => reports
  let mut output := []
  for (name, render, detail) in selected do
    let some text := render () | do
      IO.eprintln s!"Cannot generate the regulation {name} report. {detail}"
      return 1
    output := text :: output
  IO.println (String.intercalate "\n\n" output.reverse)
  return 0

def simulate (x : Plan) (n : Nat) : IO UInt32 := do
  if n == 0 || x.dailyGrams ≤ 0 || x.leadMinutes < 0 || x.leadMinutes ≥ 360 then return ← invalid
  let some b := KineticTransfer.calibrate {} | do
    IO.eprintln "Cannot calibrate the drink absorption and liver response model."
    return 1
  let mix := Mix.ofDrink x.product.drink
  let h := signals (mix.g*x.dailyGrams/3) (mix.f*x.dailyGrams/3)
  IO.println s!"{x.product.id} split three ways. {x.path.name} satiety scenario, {fmt x.leadMinutes} minutes before each meal."
  IO.println s!"Per serving estimated first-hour iAUC (pg·min/mL), GLP-1 {fmt h.glp}, GIP {fmt h.gip}, ghrelin {fmt h.ghrelin}."
  IO.println "Illustrative mixed-sugar extrapolation. Meal reductions are limited to background carbohydrate."
  IO.println "Day | breakfast / lunch / dinner displaced kcal | net kcal | liver Δ% | balance residual kcal"
  let mut s : State := {}
  for i in [:n] do
    let some t := day b.model x s | do
      IO.eprintln s!"Infeasible day {i+1}."
      return 1
    let residual := t.state.body.total - s.body.total - t.net
    s := t.state
    IO.println s!"{i+1} | {String.intercalate " / " (t.displaced.map fmt)} | {fmt t.net} | {precise (Insulin.Feeding.liverChange s.body.tissue.lipid)} | {residual}"
  return 0

def main (args : List String) : IO UInt32 := do
  let id :: dose :: days :: lead :: opts := args | invalid
  let some product := Insulin.Integration.products.find? (·.id == id) | invalid
  let some g := parseRat dose | invalid
  let some n := days.toNat? | invalid
  let some delay := parseRat lead | invalid
  let some path := (match opts.headD "energy" with
    | "energy" => some Path.energy | "glp" => some .glp | "ghrelin" => some .ghrelin
    | "combined" => some .combined | _ => none) | invalid
  let some clock := (match opts[1]?.getD "aligned" with
    | "aligned" => some (Clock.mk true false)
    | "flat" => some (Clock.mk false false)
    | "inverted" => some (Clock.mk true true)
    | _ => none) | invalid
  if opts.length > 2 then return ← invalid
  simulate ⟨product,g,delay,path,clock⟩ n

end CLI.IR.RegulationReport
