import NutriForm.CLI.IR
import NutriForm.CLI.Logistic
import NutriForm.Paths
import NutriForm.CLI.Personal
import NutriForm.Validation.MealHistory
import NutriForm.Validation.SensorPanel
import NutriForm.Validation.EatingBehavior
import NutriForm.Validation.IncidentDiabetes
import NutriForm.CLI.Food
import NutriForm.CLI.Claims
import NutriForm.CLI.Diet
import NutriForm.Numbers
import NutriForm.Protocols
import NutriForm.Questions
import NutriForm.Macros
import NutriForm.Scenarios

open NutriForm

namespace CLI

def usage := "nutriform demo\n" ++
  "nutriform food --help                               (composition and processing)\n" ++
  CLI.Personal.help ++ "\n" ++
  "nutriform logistic-certificates diabetes | vascular | artery\n" ++
  "nutriform meal-history [offsets] | sensor-panel | eating-behavior | incident-diabetes\n" ++
  "nutriform diet --help                               (validation and menu optimization)\n" ++
  "nutriform ir [mediation|causal|physiology|validate|fructose|matrix|process|course|adapt|--help]                (insulin resistance)\n" ++
  "nutriform reconcile BALANCE_ERROR DXA_ERROR            (total g)\n" ++
  "nutriform necessity [LOSS_ERROR CARB_CHANGE_ERROR]    (g/day)\n" ++
  "nutriform uv MINUTES INDEX                             (constant UV index)\n" ++
  "nutriform keto LDL_WEIGHT TG_WEIGHT [LDL_ERROR TG_ERROR]\n" ++
  Claims.help ++ "\n" ++
  "nutriform claims [1-7] | macros\n" ++
  "nutriform check ID point|ci|randomized THRESHOLD       (≥)\n" ++
  "nutriform check ID bound THRESHOLD ABSOLUTE_ERROR      (≥)\n" ++
  "nutriform glucose DOSE STOMACH CAP|unknown THRESHOLD   (g)\n" ++
  "nutriform hall ERROR                                  (g/day)\n" ++
  "Use integers, decimals or fractions with a positive denominator."

def label : Verdict → String
  | .inconsistent => "inconsistent"
  | .entailed => "entailed"
  | .refuted => "refuted"
  | .undetermined => "undetermined"

open Evidence

def intervalText (i : Interval) := s!"[{number i.lower}, {number i.upper}]"

def designText : Design → String
  | .trial => "randomized trial"
  | .trialReview => "review of randomized trials"
  | .crossover => "randomized crossover"
  | .cohort => "cohort association"

def recordText (r : Record) : String :=
  let scale := r.scope.scale
  let point := match r.estimate with
    | .subtract a b => s!"{number a} vs {number b}, difference {number r.estimate.value}"
    | .published x => number x
  let ci := match r.ci95 with
    | none => "no contrast CI entered"
    | some i =>
      let dir := match position i scale.nullValue with
        | .below => "below"
        | .above => "above"
        | .overlaps => "includes"
      s!"95% CI {intervalText i} ({dir} {scale.nullValue})"
  s!"[{r.id}] {r.scope.describe}\n  {point} {scale.unit}, {ci}. {r.note}\n" ++
    s!"  {designText r.source.design} · {r.source.url} · {r.source.locator}"

def review (t : Topic) : String :=
  let rows := String.intercalate "\n" ((forTopic t).map recordText)
  let gap := if t.matches.isEmpty then "No exact match in this library" else "Matching report available"
  s!"{t.title}\n{rows}\nScope note — {t.limit}\n{gap} for {t.openComparison.describe}."

def listTopics : IO Unit := do
  IO.println "Draft evidence index. Use claims N for original records or claims evaluate N for the integrated assessment."
  for t in topics do
    let ids := String.intercalate ", " ((forTopic t).map Record.id)
    IO.println s!"{t.title}\n  {ids}"

def query (id : String) (target : Target) (t : Rat) : IO UInt32 := do
  let some r := records.find? (fun row => row.id == id) | do
    IO.eprintln "Unknown record. Use claims to list IDs."
    return 2
  let q : Claim := ⟨r.scope, target, t⟩
  IO.println "Draft transcription. First arm relative to the second."
  IO.println (recordText r)
  match assess r q with
  | .error gap =>
    IO.eprintln <| match gap with
      | .invalidRecord => "Invalid source record."
      | .scopeMismatch => "The requested comparison differs from the study."
      | .noInterval => "No 95% confidence interval for this contrast was entered."
      | .observational => "This cohort cannot answer a randomized-comparison query."
      | .negativeError => "The discrepancy bound must be nonnegative."
    return 1
  | .ok v =>
    let kind := match target with
      | .displayed => "Displayed estimate"
      | .confidenceRange => "Value within the reported CI (interval geometry only)"
      | .randomizedReport => "Displayed randomized comparison"
      | .sensitivity e => s!"Value (assuming absolute error ≤ {number e} {r.scope.scale.unit})"
    IO.println s!"{kind} ≥ {number t} {r.scope.scale.unit} — {label v}"
    if let .ok i := assessRange r q then
      IO.println s!"Checked range {intervalText i}. No inference outside the stated comparison."
    return 0

def necessity (e c : Rat) : IO UInt32 := do
  if e < 0 || c < 0 then
    IO.eprintln "Both absolute error bounds must be nonnegative."
    return 1
  IO.println Hall.report
  IO.println s!"Assumed errors ≤ {number e} g/day on mean loss and ≤ {number c} g/day on carbohydrate change."
  if Hall.robust e c then
    IO.println "The counterexample holds throughout these bounds, given the prescribed energy cut."
  else
    IO.println "Undetermined under these bounds. This does not establish necessity."
  return 0

def uv (minutes index : Rat) : IO UInt32 := do
  if minutes < 0 || index < 0 then
    IO.eprintln "Minutes and UV Index must be nonnegative."
    return 1
  IO.println s!"Reference surface at constant UV Index {number index} for {number minutes} min."
  IO.println s!"Erythemally weighted exposure {number (UV.constantDose minutes index)} J/m²."
  IO.println "This is ambient exposure. It does not determine safe time or personal dose."
  return 0

def keto (ldl tg ldlError tgError : Rat) : IO UInt32 := do
  unless ldlError ≥ 0 ∧ tgError ≥ 0 do
    IO.eprintln "Both error bounds must be nonnegative."
    return 1
  if h : 0 < ldl ∧ 0 < tg then
    let w : OutcomeTradeoff.Weights := ⟨ldl, tg, h.1, h.2⟩
    let i := w.range ldlError tgError
    IO.println "Keto-Med, 12 weeks. Lower is preferred for both LDL and triglyceride changes."
    IO.println s!"Weighted keto minus Mediterranean-plus score {number w.displayedScoreContrast}."
    IO.println s!"Score range {intervalText i} for assumed errors of {number ldlError} and {number tgError} percentage points."
    IO.println <| match position i 0 with
      | .below => "Keto has the lower score throughout."
      | .above => "Mediterranean-plus has the lower score throughout."
      | .overlaps => if i.lower == i.upper then "Tie." else "No strict ranking throughout the range."
    IO.println "These weights express preferences over two markers. No overall health ranking follows."
    return 0
  IO.eprintln "Both weights must be positive."
  return 1

def glucose (o : Observation) (t : Rat) : IO UInt32 := do
  IO.println s!"Single dose {o.dose} g, stomach {o.stomach} g, other unabsorbed ≤ {o.cap} g"
  let v := check o t
  IO.println s!"Absorbed ≥ {t} g — {label v}"
  match o.bounds with
  | none =>
    IO.eprintln "No compatible state. Require 0 ≤ stomach ≤ dose and a nonnegative cap."
    return 1
  | some i =>
    IO.println s!"Possible absorption [{i.lower}, {i.upper}] g"
    IO.println s!"At the endpoints, other unabsorbed = {o.upper - i.lower} g and {o.upper - i.upper} g."
    return 0

def hall (e : Rat) : IO UInt32 := do
  if e < 0 then
    IO.eprintln "The discrepancy bound must be nonnegative."
    return 1
  let r := Hall2015.report
  IO.println s!"Draft sensitivity analysis (PMID {r.pmid}), carb minus fat restriction"
  IO.println s!"Reported fat loss contrast {r.contrast} g/day, assumed discrepancy ≤ {e} g/day"
  IO.println s!"Underlying contrast ≥ 0 g/day — {label (Hall2015.checkDirection e)}"
  if let some i := r.bounds e then
    IO.println s!"Possible contrast [{i.lower}, {i.upper}] g/day"
  return 0

def demo : IO UInt32 := do
  IO.println Hall.report
  IO.println ""
  IO.println "Synthetic glucose example with no extra cap, then a 10 g cap"
  let _ ← glucose Glucose.baseline Glucose.target
  IO.println ""
  let _ ← glucose Glucose.measured Glucose.target
  IO.println ""
  hall 36

def invalid : IO UInt32 := do
  IO.eprintln usage
  return 2

end CLI

open CLI in
def dispatch (args : List String) : IO UInt32 := do
  match args with
  | [] | ["demo"] => demo
  | "food" :: rest => CLI.Food.main rest
  | "diet" :: rest => CLI.Diet.main rest
  | "personal" :: opts => CLI.Personal.run opts
  | ["meal-history"] => Validation.MealHistory.run false
  | ["meal-history","offsets"] => Validation.MealHistory.run true
  | ["sensor-panel"] => Validation.SensorPanel.run
  | "eating-behavior" :: rest => Validation.EatingBehavior.run rest
  | ["logistic-certificates",panel] => CLI.Logistic.run panel
  | ["incident-diabetes"] => do
    let path ← NutriForm.Paths.data "build/incident-diabetes/diabetes.tsv"
    unless ← System.FilePath.pathExists path do
      IO.eprintln s!"{path}: missing incident-diabetes survey data. Run scripts/prepare_incident_diabetes.py."
      return 2
    Validation.IncidentDiabetes.report path
    return 0
  | ["--help"] | ["-h"] => IO.println usage; return 0
  | "ir" :: rest => IR.main rest
  | ["reconcile", balance, dxa] =>
    let some b := parseRat balance | invalid
    let some d := parseRat dxa | invalid
    if b < 0 || d < 0 then
      IO.eprintln "Both error bounds must be nonnegative."
      return 1
    let i := Hall.commonRange b d
    if i.upper < i.lower then
      IO.eprintln "Inconsistent under these bounds. The two total error budgets must sum to at least 125 g."
      return 1
    IO.println "Assuming a shared mean loss in grams for both methods, including all discrepancies."
    IO.println s!"Compatible mean fat loss {intervalText i} g."
    return 0
  | ["necessity"] => IO.println Hall.report; return 0
  | ["necessity", e, c] =>
    let some le := parseRat e | invalid
    let some ce := parseRat c | invalid
    necessity le ce
  | ["uv", minutes, index] =>
    let some m := parseRat minutes | invalid
    let some u := parseRat index | invalid
    uv m u
  | ["keto", ldl, tg] =>
    let some l := parseRat ldl | invalid
    let some t := parseRat tg | invalid
    keto l t 0 0
  | ["keto", ldl, tg, le, te] =>
    let some l := parseRat ldl | invalid
    let some t := parseRat tg | invalid
    let some a := parseRat le | invalid
    let some b := parseRat te | invalid
    keto l t a b
  | ["macros"] => IO.println Macros.summary; return 0
  | ["claims"] => listTopics; return 0
  | "claims" :: verb :: opts =>
    if ["evaluate","judge","absolute","compare","validate","export","--help"].contains verb then
      if verb == "--help" then
        IO.println Claims.help
        return 0
      return ← Claims.run (verb :: opts)
    let [index] := [verb] ++ opts | invalid
    let some n := index.toNat? | invalid
    if n == 0 then return ← invalid
    let some topic := Evidence.topics[n-1]? | invalid
    IO.println "Draft evidence. CIs describe statistical uncertainty and are not guarantees."
    IO.println (review topic)
    IO.println s!"See claims evaluate {n} for the expanded evaluation and validation."
    return 0
  | ["check", id, mode, threshold] =>
    let some t := parseRat threshold | invalid
    match mode with
    | "point" => query id .displayed t
    | "ci" => query id .confidenceRange t
    | "randomized" => query id .randomizedReport t
    | _ => invalid
  | ["check", id, "bound", threshold, error] =>
    let some t := parseRat threshold | invalid
    let some e := parseRat error | invalid
    query id (.sensitivity e) t
  | ["glucose", dose, stomach, cap, target] =>
    let some d := parseRat dose | invalid
    let some s := parseRat stomach | invalid
    let some t := parseRat target | invalid
    if cap == "unknown" then return ← glucose (emptyingOnly d s) t
    let some c := parseRat cap | invalid
    glucose ⟨d, s, c⟩ t
  | ["hall", error] =>
    let some e := parseRat error | invalid
    hall e
  | _ => invalid

/-- Preserve streaming for large CSVs. Only add a fallback if the command
    returned a failure code without writing to either stream. -/
private def monitor (stream : IO.FS.Stream) (wrote : IO.Ref Bool) : IO.FS.Stream :=
  { stream with
    putStr := fun s => do wrote.set true; stream.putStr s
    write := fun bytes => do wrote.set true; stream.write bytes }

def main (args : List String) : IO UInt32 := do
  try
    let wrote ← IO.mkRef false
    let out := monitor (← IO.getStdout) wrote
    let err := monitor (← IO.getStderr) wrote
    let code ← IO.withStdout out (IO.withStderr err (dispatch args))
    if code != 0 && !(← wrote.get) then
      let command := args.headD "demo"
      if code == 2 then
        IO.eprintln s!"nutriform {command}: invalid arguments or missing input. Check --help and NUTRIFORM_DATA_ROOT."
      else
        IO.eprintln s!"nutriform {command}: evaluation failed. Check assumptions, model files and data coverage."
    return code
  catch err =>
    IO.eprintln s!"nutriform: {err}"
    return 2
