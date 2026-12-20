module
public import NutriForm.Validation.MealTransfer
public import NutriForm.CLI.Pathways

@[expose] public section
namespace CLI.IR.MealReport
open NutriForm NutriForm.Validation NutriForm.Validation.Meals Pathways

def usage := "nutriform ir validate meals [timing|order|pairing|energy|individual|csv]\n" ++
  "nutriform ir meals PRODUCT GRAMS_PER_DAY DAYS MINUTES_AFTER_MEAL [DISPLACED_FRACTION]\n" ++
  "nutriform ir meals combine ADDED_CARB_G PROTEIN_G FAT_G\n" ++
  "nutriform ir meals response GLUCOSE_25G_SIGNED_IAUC"

def invalid : IO UInt32 := do IO.eprintln usage; return 2

def values (xs : List Rat) := String.intercalate " | " (xs.map precise)

def csvRow (r : Result) : String :=
  String.intercalate "," [r.suite,r.study,r.arm,r.unit,precise r.observed,precise r.baseline,
    precise r.predicted,precise r.errors.1,precise r.errors.2]

def csv (_ : Unit) : Option String := do
  let c ← Compensation.fitted
  let rows := Order.comparisons ++ (← Pairing.comparisons false) ++ (← Pairing.comparisons true) ++
    Compensation.buffet c ++ Compensation.lunch c ++ (← Individual.leaveOneOut) ++
    (← Individual.comparisons) ++ (← MealTransfer.groups ()).flatMap Prod.snd
  return String.intercalate "\n" (["suite,study,arm,unit,observed,baseline,prediction,baseline_error,error"] ++
    rows.map csvRow)

def table (title : String) (rows : List Result) : Option String := do
  let (a,b) ← mae rows
  let lines := rows.map fun r => r.arm ++ " | " ++ values [r.observed,r.baseline,r.predicted]
  return String.intercalate "\n" ([title ++ " | observed | baseline | prediction"] ++ lines ++
    ["MAE | — | " ++ values [a,b]])

def orders : Option String := do
  let groups := [("order_peak","Incremental glucose peak, mg/dL"),
    ("order_glucose","Glucose iAUC 180 min, mg·min/dL"),
    ("order_insulin","Insulin iAUC 180 min, µU·min/mL")]
  let reports ← groups.mapM fun (key,title) =>
    table title (Order.comparisons.filter (·.suite == key))
  return String.intercalate "\n" ([
    "Meal order. Fit bread-only carbohydrate course in Shukla 2019, test bread + OJ in Shukla 2017.",
    "Both forecasts use the test study's carbohydrate-first reference. Together is midpoint interpolation."
    ] ++ reports)

def pairing : Option String := do
  let peak ← table "Peak contrast, mg/dL" (← Pairing.comparisons false)
  let area ← table "Signed 120 min area contrast, mg·min/dL" (← Pairing.comparisons true)
  return String.intercalate "\n" [
    "Added nutrients. Fit Meng bread challenges, test Giuntini bread + juice recipes.",
    "Baseline counts added carbohydrate alone. Peak and area use differences of group curves.",
    peak,area,"Four contrasts share one cohort. Cheese supplies both fat and protein."]

def energy : Option String := do
  let c ← Compensation.fitted
  let buffet ← table "Davis net change, kcal/day" (Compensation.buffet c)
  let lunch ← table "Preload plus lunch vs water, kcal" (Compensation.lunch c)
  return String.intercalate "\n" [
    s!"Kuzma A estimated {precise (100*c)}% displacement of drink calories. Baseline assumes none.",
    buffet,"Davis targets reconstructed from changes in food macros and beverage sugar.",
    lunch,"The one-hour lunch test has a different time window from the eight-day calibration."]

def individual : Option String := do
  let b ← Individual.fit
  let (a,e) ← mae (← Individual.leaveOneOut)
  let rs ← Individual.comparisons
  let (a',e') ← mae rs
  let wins := (rs.filter fun r => r.errors.2 < r.errors.1).length
  return String.intercalate "\n" [
    "Meyer-Gerspach. Predict 75 g signed glucose iAUC from each person's 25 g challenge (mmol·min/L).",
    s!"Lean cohort fit {precise b.intercept} + ({precise b.slope} × measured 25 g response).",
    "Mean absolute error | training mean | individual regression",
    "Leave one of 12 training participants out | " ++ values [a,e],
    "12 excluded participants in the second cohort | " ++ values [a',e'],
    s!"Individual fit closer for {wins}/{rs.length} excluded participants. Same study, separate cohorts."]

def timing (_ : Unit) : Option String := do
  let lines ← (← MealTransfer.groups ()).mapM fun (name,rs) => do
    let scores ← ["Price","Hohenheim","Davis"].mapM fun study => do
      let (_,b) ← mae (rs.filter (·.study == study))
      return b
    return name ++ " | " ++ values (scores ++ [← MealTransfer.timingGap rs])
  return String.intercalate "\n" ([
    "Daily simulation. With meals at zero delay, between meals at +120 min.",
    "Variant | Price MAE | Hohenheim MAE | Davis HFCS liver MAE (pp) | with−between OJ Matsuda gap"
    ] ++ lines ++ [
    "Hohenheim reported gap +0.96 (nonsignificant). The clock tracks delivery relative to six-hour boundaries.",
    "Half displaced and zero snack displacement are sensitivity checks. The other compensated runs use Kuzma A."])

def report (args : List String) : IO UInt32 := do
  if ![[],["timing"],["order"],["pairing"],["energy"],["individual"],["csv"]].contains args then
    return ← invalid
  let reports : List (String × (Unit → Option String) × String) := [
    ("timing", fun () => timing (), "Check the Price, Hohenheim and Davis timing protocols."),
    ("order", fun () => orders, "Check the carbohydrate-first reference and held-out meal orders."),
    ("pairing", fun () => pairing, "Check the Meng training doses and Giuntini carbohydrate, fat and protein contrasts."),
    ("energy", fun () => energy, "Check the Kuzma displacement fit and the Davis and preload comparisons."),
    ("individual", fun () => individual, "Check paired 25 g and 75 g responses in the Meyer-Gerspach cohorts.")]
  let selected : List (String × (Unit → Option String) × String) := if args == ["csv"] then
      [("csv", fun () => csv (), "Check the meal pairing, compensation, individual-response and timing comparisons.")]
    else if let [name] := args then reports.filter (fun (key,_,_) => key == name)
    else reports
  let mut output := []
  for (name, render, detail) in selected do
    let some text := render () | do
      IO.eprintln s!"Cannot generate the meal {name} report. {detail}"
      return 1
    output := text :: output
  IO.println (String.intercalate "\n\n" output.reverse)
  return 0

open Insulin.Integration Insulin.MealSchedule in
def course (p : Product) (grams : Rat) (days minutes : Nat) (c : Rat) : IO UInt32 := do
  if grams ≤ 0 || days == 0 || minutes ≥ 360 || minutes % 30 != 0 then
    IO.eprintln "Use positive daily grams and days, and a delay of 0–330 minutes in 30-minute steps."
    return 2
  let some d := prepare (ofProduct p grams (minutes/30) c) | do
    IO.eprintln "Infeasible serving plan. The modeled background contains 250 g/day of carbohydrate."
    return 2
  let some b := KineticTransfer.calibrate {} | do
    IO.eprintln "Cannot calibrate the drink absorption and liver response model."
    return 1
  IO.println s!"{p.id}, {fmt grams} g/day in three servings at +{minutes} min. Fraction displaced {precise c}."
  IO.println s!"Background carbohydrate displaced {fmt d.displaced} g/day. Unavailable fructose {fmt d.unabsorbed} g/day. Net {fmt d.net} kcal/day."
  IO.println s!"Before the block boundary {fmt (100*d.food.fastFraction)}% of available drink carbohydrate enters. The remainder carries forward."
  IO.println "Simulation only. Day | liver Δ% | glycogen kcal | energy residual kcal"
  let mut state := initial
  for i in [:days] do
    let some t := day b.model state d | do
      IO.eprintln s!"Infeasible state at day {i+1}."
      return 1
    state := t
    let residual := t.body.total - initial.body.total - (i+1 : Nat)*d.net
    IO.println s!"{i+1} | {precise (Insulin.Feeding.liverChange t.body.tissue.lipid)} | {fmt t.body.tissue.glycogen} | {residual}"
  return 0

def main (args : List String) : IO UInt32 := do
  match args with
  | ["combine",carb,protein,fat] =>
    let some [a,b,c] := [carb,protein,fat].mapM parseRat | invalid
    if a < 0 || b < 0 || c < 0 then return ← invalid
    let some p := Pairing.fit Pairing.Curve.peak | do
      IO.eprintln "Cannot fit the peak glucose model for meal pairing."
      return 1
    let some q := Pairing.fit Pairing.Curve.area | do
      IO.eprintln "Cannot fit the glucose area model for meal pairing."
      return 1
    let x : Pairing.Additions := ⟨a,b,c⟩
    IO.println "Estimated changes from a white-bread reference, fitted on separate starch, tuna and butter additions."
    IO.println s!"Incremental peak {precise (Pairing.predict p x)} mg/dL, signed 120 min area {precise (Pairing.predict q x)} mg·min/dL."
    if a > 50 || b > 50 || c > 222/10 then IO.println "Outside the measured dose range."
    return 0
  | ["response",area] =>
    let some x := parseRat area | invalid
    let some b := Individual.fit | do
      IO.eprintln "Cannot fit the individual 75 g glucose response comparison."
      return 1
    IO.println s!"Research comparison for 75 g, mmol·min/L. Mean {fmt Individual.population}, fitted {fmt (Individual.predict b x)}."
    IO.println "The regression worsened external cohort error. It is unsuitable for personal guidance."
    return 0
  | id :: dose :: days :: minutes :: opts =>
    let some p := Insulin.Integration.products.find? (·.id == id) | invalid
    let some grams := parseRat dose | invalid
    let some n := days.toNat? | invalid
    let some t := minutes.toNat? | invalid
    let c ← match opts with
      | [] =>
        let some c := Compensation.fitted | do
          IO.eprintln "Cannot fit Kuzma beverage compensation. Supply a displacement fraction from 0 to 1 explicitly."
          return 2
        pure c
      | [a] =>
        let some c := parseRat a | return ← invalid
        pure c
      | _ => return ← invalid
    course p grams n t c
  | _ => invalid
end CLI.IR.MealReport
