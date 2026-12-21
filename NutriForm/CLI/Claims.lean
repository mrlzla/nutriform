module
public import NutriForm.ClaimGuides
public import NutriForm.Validation.ClaimTransfer
public import NutriForm.Validation.Reliability
public import NutriForm.Validation.Expanded
public import NutriForm.Validation.MechanismChecks
public import NutriForm.Validation.OmegaEvents
public import NutriForm.Validation.OmegaTrials
public import NutriForm.Numbers
public import NutriForm.Validation.DiabetesLong
public import Lean.Data.Json

@[expose] public section
namespace CLI.Claims
open NutriForm Evidence ClaimEvaluation Validation ClaimTransfer
open Lean (Json toJson)

def help := "nutriform claims evaluate [1-7]\n" ++
  "nutriform claims judge ID lower|higher [report|randomized|clinical [MARGIN [EXTRA_ERROR]]]\n" ++
  "nutriform claims absolute ID BASELINE_PER_1000\n" ++
  "nutriform claims compare FAMILY [MARGIN]\n" ++
  "nutriform claims validate [csv|rows|models] | claims export\n" ++
  "nutriform claims reliability [directions|rows|stress|expanded|survival|selection|mechanisms|mechanism-stress|omega-joint|omega-events|omega-trials]"

def invalid (msg : String := "") : IO UInt32 := do
  if !msg.isEmpty then IO.eprintln msg
  IO.eprintln help
  return 2

def fmt := DiabetesLong.decimal 6

def design : Design → String
  | .trial => "randomized trial"
  | .crossover => "randomized crossover"
  | .trialReview => "review of randomized trials"
  | .cohort => "cohort association"

def direction (d : Direction) := if d == .lower then "lower" else "higher"

def csv (cells : List String) : String :=
  String.intercalate "," (cells.map fun s => "\"" ++ s.replace "\"" "\"\"" ++ "\"")

def value (x : Rat) : String :=
  if 1000 % x.den == 0 then number x else fmt x

def limits (i : Interval) := s!"[{value i.lower}, {value i.upper}]"

def measure (r : Record) :=
  s!"{value r.estimate.value} {r.scope.scale.unit}" ++
    (r.ci95.elim "" fun i => s!" (95% CI {limits i})")

def brief (e : Entry) (d : Direction) : String :=
  let r := e.record
  let result := evaluate e {scope := r.scope, direction := d}
  s!"[{r.id}] {r.scope.describe} · {design r.source.design} · {e.outcome.label}\n" ++
  s!"  {measure r}. Testing {direction d} · {result.status.label}."

def judge (id dir : String) (args : List String) : IO UInt32 := do
  let some e := ClaimEvaluation.find? id | invalid "Unknown evidence ID."
  let d ← match dir with
    | "higher" => pure Direction.higher
    | "lower" => pure Direction.lower
    | _ => return ← invalid
  let policy ← match args[0]?.getD "report" with
    | "report" => pure Policy.report
    | "randomized" => pure Policy.randomized
    | "clinical" => pure Policy.clinical
    | _ => return ← invalid
  if args.length > 3 then return ← invalid
  let some margin := parseRat (args[1]?.getD "0") | invalid
  let some extra := parseRat (args[2]?.getD "0") | invalid
  let r := e.record
  let q : Request := ⟨r.scope,d,policy,margin,extra⟩
  let result := evaluate e q
  if result.status == .invalid then return ← invalid "Margins and additional errors must be nonnegative."
  IO.println s!"{r.scope.describe} · {e.outcome.label} · {design r.source.design}"
  IO.println s!"{measure r}. {r.note}"
  IO.println s!"Question · {direction d} than the null {value r.scope.scale.nullValue} by more than {value margin} {r.scope.scale.unit}"
  IO.println result.status.label
  if let some band := result.band then
    IO.println s!"Directed interval {limits band} after ±{value extra} extra error. Positive favors the requested direction."
  if r.source.design == .cohort then IO.println "Association only. No causal inference."
  IO.println s!"{r.source.url} · {r.source.locator}"
  return 0

def absoluteReport (id input : String) : IO UInt32 := do
  let some e := ClaimEvaluation.find? id | invalid "Unknown evidence ID."
  let some x := parseRat input | invalid
  let some band := absolute e x | invalid "Requires a clinical risk ratio with CI and compatible baseline risk in 0–1000."
  IO.println e.record.scope.describe
  IO.println s!"Assume {value x} comparator events per 1,000 people over the same period."
  IO.println s!"Fewer per 1,000 · {value (x*(1-e.record.estimate.value))} with mapped interval {limits band}."
  IO.println "Negative means more events. The assumed baseline is fixed. This is a population scenario."
  IO.println e.record.source.url
  return 0

def agreementText (a : Agreement) : String :=
  s!"{direction a.direction} · {a.status}. Estimates over margin {a.same}/{a.studies}." ++
    if a.intervals == 0 then "" else s!" Intervals over margin {a.separated}/{a.intervals} entered."

def compareFamily (id : String) (input : String) : IO UInt32 := do
  let some f := families.find? (·.id == id) | invalid "Use claims validate for family IDs."
  let some margin := parseRat input | invalid
  let some result := agreement f margin | invalid "Invalid margin or family."
  IO.println s!"{f.endpoint} · margin {value margin} {f.scale.unit}"
  IO.println (agreementText result)
  IO.println f.assumption
  for key in f.training ++ f.excluded do
    let some r := ClaimEvaluation.find? key | do
      IO.eprintln s!"Evidence record {key} required for family {id} is missing."
      return 1
    let some obs := observation f key | do
      IO.eprintln s!"Evidence record {key} has no compatible observation for family {id}."
      return 1
    let role := if f.training.contains key then "fit" else "test"
    IO.println s!"  {role} · {obs.cohort} [{key}] {value obs.value} {f.scale.unit} · {r.record.source.url}"
  return 0

def familySummary (f : Family) (rotation := false) : Option (List String) := do
  let rows ← evaluateFamily f rotation
  let s ← score rows
  let cross ← agreement f
  return [f.id, f.endpoint, f.scale.unit,if rotation then "rotate" else "fixed",
    toString s.n,fmt s.nullMAE,fmt s.averageMAE,fmt s.cautiousMAE,
    toString s.wins,toString s.ties,toString s.sameSign,f.assumption,agreementText cross]

def familiesFor (t : Topic) := families.filter (·.topic == t)

def modelRows (t : Topic) : Option (List (List String)) := do
  let suites ← modelSuites t
  suites.mapM fun s => do
    let (a,b) ← Benchmark.assess s
    let n : Rat := a.nStudies
    let adjusted := s.test.map fun r =>
      let y := (n*r.predicted+r.baseline)/(n+1)
      {r with predicted := y,low := y,high := y}
    let c ← Benchmark.score adjusted
    return [s.name,s.endpoint,s.unit,s.baselineName,s.mechanismName,
      toString a.nStudies,toString b.nStudies,fmt b.baseline,fmt b.model,fmt c.model,
      String.intercalate " / " (Benchmark.studies s.test),s.assumptions]

def validation (args : List String) : IO UInt32 := do
  unless splitValid do return ← invalid "The study partition failed validation."
  if args == ["models"] then
    IO.println "module,endpoint,unit,baseline,mechanism,training_groups,test_groups,baseline_mae,mechanism_mae,adjusted_mae,test_ids,limits"
    for t in topics do
      let some rows := modelRows t | do
        IO.eprintln s!"Cannot score the model benchmarks for {t.title}."
        return 1
      for row in rows do IO.println (csv row)
    return 0
  unless [[],["csv"],["rows"]].contains args do return ← invalid
  let raw := args == ["rows"]
  let table := args == ["csv"]
  if raw then
    IO.println "family,split,training_cohorts,excluded_cohort,evidence_id,unit,observed,null,average,cautious"
  else if table then
    IO.println "family,endpoint,unit,split,n_test,null_mae,average_mae,cautious_mae,cautious_wins,ties,sign_matches,limits,agreement"
  else
    IO.println "Excluded-study MAE. Compare within each row. Cautious adds one study of weight at no difference."
    IO.println "Family | unit | studies | null | training mean | cautious | wins vs mean | sign matches"
  for rotate in [false,true] do
    if rotate && !raw && !table then IO.println "Rotation · exclude one cohort in turn. Reuses these same studies."
    for f in families do
      let some cells := familySummary f rotate | do
        IO.eprintln s!"Cannot summarize family {f.id} (rotate={rotate})."
        return 1
      if raw then
        let some forecasts := evaluateFamily f rotate | do
          IO.eprintln s!"Cannot compute held-out contrasts for family {f.id} (rotate={rotate})."
          return 1
        for row in forecasts do
          let m := row.model
          IO.println (csv ([f.id,cells[3]!,String.intercalate " / " m.train,row.test.cohort,row.test.id,
            f.scale.unit] ++ [row.test.value,m.nullValue,m.average,m.cautious].map fmt))
      else if table then IO.println (csv cells)
      else IO.println (String.intercalate " | " ([0,2,4,5,6,7,8,10].map (cells[·]!)))
  return 0

def diagnostics (t : Topic) : Option (List String) := do
  if t != .insulin then return []
  let b ← beverageRange
  let main ← Longitudinal.compare .resistance
  let alt ← Longitudinal.compare .resistance false true
  return [
    s!"Juice minus sucrose · predicted Matsuda contrasts across four Davis-calibrated hypotheses {limits b}, observed {value Insulin.Drinks.Pilot.contrast}. No HFCS arm in the pilot.",
    s!"AUC versus AUC plus peak · held-out fasting resistance MAE {fmt main.external.1} vs {fmt main.external.2} in {main.testing} people. Denser test grid {fmt alt.external.1} vs {fmt alt.external.2}."]

def gapText (g : Guide) : String :=
  let scope := g.topic.openComparison
  let hits := query library {scope, direction := .lower}
  if hits.isEmpty then s!"No exact record · {scope.describe}"
  else s!"Matching records · {String.intercalate ", " (hits.map Prod.fst)}"

def showTopic (t : Topic) : IO UInt32 := do
  let g := guide t
  IO.println s!"{t.title}\n{g.answer}"
  for (label,note) in g.context do IO.println s!"{label} · {note}"
  for p in g.probes do
    let some e := ClaimEvaluation.find? p.id | do
      IO.eprintln s!"Evidence record {p.id} required for {t.title} is missing."
      return 1
    IO.println (brief e p.direction)
    IO.println s!"  {e.record.note} {e.record.source.url}"
  IO.println g.missing
  IO.println (gapText g)
  for (label,url) in contextLinks t do IO.println s!"{label} · {url}"
  let some extra := diagnostics t | do
    IO.eprintln s!"Cannot compute the beverage and fasting-resistance comparisons for {t.title}."
    return 1
  for d in extra do IO.println d
  IO.println "Transfer checks · MAE for null / training mean / cautious. Forecasts do not change the evidence decision."
  for f in familiesFor t do
    let some cells := familySummary f | do
      IO.eprintln s!"Cannot summarize the held-out comparisons for family {f.id}."
      return 1
    IO.println s!"  {f.endpoint} ({f.scale.unit}) · {String.intercalate " / " ((cells.drop 5).take 3)}"
    IO.println s!"  {cells[12]!} {f.assumption}"
  let some models := modelRows t | do
    IO.eprintln s!"Cannot score the model benchmarks for {t.title}."
    return 1
  for m in models do
    IO.println s!"Related model · {m[1]!} · {m[2]!} · baseline {m[7]!}, model {m[8]!}, adjusted {m[9]!}"
  return 0

def entryJson (e : Entry) : Option Json := do
  let r := e.record
  let p ← probeFor e
  let make := fun (policy : Policy) => (evaluate e {scope := r.scope, direction := p.direction,policy}).status.label
  return Json.mkObj [("id",toJson r.id),("cohort",toJson e.cohort),("design",toJson (design r.source.design)),
    ("outcome",toJson e.outcome.label),("scope",toJson r.scope.describe),("direction",toJson (direction p.direction)),
    ("value",toJson (measure r)),("note",toJson r.note),("source",toJson r.source.url),("locator",toJson r.source.locator),
    ("report",toJson (make .report)),("randomized",toJson (make .randomized)),("clinical",toJson (make .clinical))]

def topicJson (t : Topic) : Option Json := do
  let g := guide t
  let entries ← g.probes.mapM fun p => do entryJson (← ClaimEvaluation.find? p.id)
  let tests ← (familiesFor t).mapM fun f => familySummary f
  return Json.mkObj [("title",toJson t.title),("answer",toJson g.answer),("gap",toJson (gapText g)),
    ("limit",toJson g.missing),("context",toJson g.context),("links",toJson (contextLinks t)),
    ("records",toJson entries),("tests",toJson tests),("diagnostics",toJson (← diagnostics t)),
    ("models",toJson (← modelRows t))]

def reliability (mode : String) : IO UInt32 := do
  if mode == "omega-joint" then return ← OmegaJoint.run
  if mode == "omega-events" then return ← OmegaEvents.run
  if mode == "omega-trials" then return ← OmegaTrials.run
  if ["mechanisms","mechanism-stress"].contains mode then
    match MechanismChecks.report mode with
    | .error msg =>
      IO.eprintln msg
      return 1
    | .ok (header,rows) =>
      IO.println header
      for row in rows do IO.println (csv row)
      return 0
  let config ← match Expanded.table mode with
    | none => pure (Reliability.table mode)
    | some (header,runTable) => do
      let some panel := Expanded.panel | do
        IO.eprintln "Invalid expanded study registry. Review source roles, units and rounding."
        return 1
      pure (some (header,fun f => runTable f (panel.filter (·.family == f.id))))
  let some (header,report) := config
    | return ← invalid "Choose directions, rows, stress, expanded, survival, selection, mechanisms, mechanism-stress, omega-joint, omega-events or omega-trials."
  let mut output := #[header]
  for family in families do
    let some rows := report family | do
      IO.eprintln s!"Reliability analysis failed for {family.id} in {mode}. Check the study split, units and model inputs."
      return 1
    for row in rows do output := output.push (csv row)
  for line in output do IO.println line
  return 0

def run (args : List String) : IO UInt32 := do
  unless covered && splitValid do return ← invalid "Invalid claim coverage or study split."
  match args with
  | ["reliability"] => reliability "directions"
  | ["reliability",mode] => reliability mode
  | ["evaluate"] =>
    IO.println "Seven scoped answers. Use claims evaluate N for evidence, study exclusions and remaining gaps."
    for t in topics do
      IO.println s!"{t.title}\n{(guide t).answer}"
    return 0
  | ["evaluate",id] =>
    let some n := id.toNat? | return ← invalid
    if n == 0 then return ← invalid
    let some t := topics[n-1]? | return ← invalid
    showTopic t
  | "judge" :: id :: dir :: opts => judge id dir opts
  | ["compare",id] => compareFamily id "0"
  | ["compare",id,m] => compareFamily id m
  | ["absolute",id,x] => absoluteReport id x
  | "validate" :: opts => validation opts
  | ["export"] =>
    let mut all := #[]
    for t in topics do
      let some result := topicJson t | do
        IO.eprintln s!"Cannot export {t.title}. Check its evidence records and held-out comparisons."
        return 1
      all := all.push result
    IO.println (toJson all).compress
    return 0
  | _ => invalid

end CLI.Claims
