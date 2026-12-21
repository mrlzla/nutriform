module
public import NutriForm.Hash.SHA256
public import NutriForm.Paths
public import Lean.Data.Json.Parser

/-! Conclusion records: aggregate answers, mediation paths and tissue forecasts, each tied to
    the analysis commit, input digests, assumptions and passed checks. This is the Lean
    implementation of `scripts/conclusion_records.py`. The Python script remains an
    independent replication, and the tests require byte-identical output. -/
@[expose] public section
namespace NutriForm.Records

/-- JSON with ordered object keys. -/
inductive J where
  | null
  | bool (b : Bool)
  | int (n : Int)
  | num (text : String)
  | str (s : String)
  | arr (xs : List J)
  | obj (kvs : List (String × J))
  deriving Inhabited

def hex4 (n : Nat) : String :=
  let d (k : Nat) : Char := "0123456789abcdef".toList[k % 16]!
  String.ofList [d (n / 4096), d (n / 256), d (n / 16), d n]

/-- Python's `json.dumps` string escaping with `ensure_ascii=False`. -/
def quote (s : String) : String :=
  let esc (c : Char) : String :=
    match c with
    | '"' => "\\\""
    | '\\' => "\\\\"
    | '\n' => "\\n"
    | '\r' => "\\r"
    | '\t' => "\\t"
    | '\x08' => "\\b"
    | '\x0c' => "\\f"
    | c => if c.toNat < 0x20 then "\\u" ++ hex4 c.toNat else c.toString
  "\"" ++ String.join (s.toList.map esc) ++ "\""

def pad (level : Nat) : String := String.ofList (List.replicate (2 * level) ' ')

/-- Python's `json.dumps(indent=2, ensure_ascii=False)`. -/
partial def render (j : J) (level : Nat := 0) : String :=
  match j with
  | .null => "null"
  | .bool b => if b then "true" else "false"
  | .int n => toString n
  | .num t => t
  | .str s => quote s
  | .arr [] => "[]"
  | .arr xs =>
    "[\n" ++ ",\n".intercalate (xs.map fun x => pad (level+1) ++ render x (level+1)) ++
      "\n" ++ pad level ++ "]"
  | .obj [] => "{}"
  | .obj kvs =>
    "{\n" ++ ",\n".intercalate (kvs.map fun (k, v) => pad (level+1) ++ quote k ++ ": " ++
      render v (level+1)) ++ "\n" ++ pad level ++ "}"

/-- A decimal string as sign, significant digits and point position, so that the value is
    `0.digits × 10^point`. -/
structure Decimal where
  negative : Bool
  digits : List Char
  point : Int

def Decimal.parse (text : String) : Option Decimal := do
  let (negative, rest) :=
    if text.startsWith "-" then (true, toString (text.drop 1))
    else if text.startsWith "+" then (false, toString (text.drop 1)) else (false, text)
  let (body, exponent) ← match rest.splitOn "e" with
    | [b] => some (b, (0 : Int))
    | [b, e] => do
      let e := if e.startsWith "+" then toString (e.drop 1) else e
      some (b, ← e.toInt?)
    | _ => none
  let (whole, frac) ← match body.splitOn "." with
    | [w] => some (w.toList, ([] : List Char))
    | [w, f] => some (w.toList, f.toList)
    | _ => none
  let all := whole ++ frac
  guard (all.all Char.isDigit && !all.isEmpty)
  let lead := (all.takeWhile (· == '0')).length
  let digits := ((all.drop lead).reverse.dropWhile (· == '0')).reverse
  return ⟨negative, digits, (whole.length : Int) - lead + exponent⟩

/-- Python's `repr(float(s))` for a decimal with at most 15 significant digits, where the
    shortest round-trip representation keeps exactly those digits. -/
def Decimal.repr (d : Decimal) : String :=
  let sign := if d.negative then "-" else ""
  if d.digits.isEmpty then sign ++ "0.0" else
  let m := d.digits
  let exp10 := d.point - 1
  if -4 ≤ exp10 && exp10 < 16 then
    if d.point ≤ 0 then sign ++ "0." ++ String.ofList (List.replicate (-d.point).toNat '0' ++ m)
    else if d.point.toNat ≥ m.length then
      sign ++ String.ofList (m ++ List.replicate (d.point.toNat - m.length) '0') ++ ".0"
    else sign ++ String.ofList (m.take d.point.toNat) ++ "." ++ String.ofList (m.drop d.point.toNat)
  else
    let e := toString exp10.natAbs
    sign ++ String.ofList (m.take 1) ++ (if m.length > 1 then "." ++ String.ofList (m.drop 1) else "") ++
      (if exp10 < 0 then "e-" else "e+") ++ (if e.length < 2 then "0" else "") ++ e

/-- Exact value of a decimal, for comparisons. -/
def Decimal.value (d : Decimal) : Rat :=
  let n : Nat := (String.ofList d.digits).toNat?.getD 0
  let scale : Int := d.point - d.digits.length
  let v : Rat := if scale ≥ 0 then (n * 10 ^ scale.toNat : Nat) else (n : Rat) / (10 ^ (-scale).toNat : Nat)
  if d.negative then -v else v

abbrev M := ExceptT String IO

def liftE {α : Type} (e : Except String α) : M α := ExceptT.mk (pure e)

def require (ok : Bool) (message : String) : M Unit := unless ok do throw message

def float (s : String) : M J := do
  let some d := Decimal.parse s | throw s!"Not a number: {s}"
  require (d.digits.length ≤ 15) s!"Too many digits for an exact float repr: {s}"
  return .num d.repr

def value (s : String) : M Rat := do
  let some d := Decimal.parse s | throw s!"Not a number: {s}"
  return d.value

abbrev Row := List (String × String)

def Row.get (r : Row) (k : String) : M String :=
  match r.lookup k with
  | some v => pure v
  | none => throw s!"Missing column {k}"

def Row.json (r : Row) : J := .obj (r.map fun (k, v) => (k, .str v))

/-- One CSV line, with double-quoted fields and doubled quotes inside them. -/
def csvFields (line : String) : List String := Id.run do
  let mut fields : Array String := #[]
  let mut cur : List Char := []
  let mut quoted := false
  let mut cs := line.toList
  while !cs.isEmpty do
    match cs with
    | c :: rest =>
      cs := rest
      if quoted then
        if c == '"' then
          match rest with
          | '"' :: rest' => cur := '"' :: cur; cs := rest'
          | _ => quoted := false
        else cur := c :: cur
      else if c == '"' then quoted := true
      else if c == ',' then
        fields := fields.push (String.ofList cur.reverse)
        cur := []
      else cur := c :: cur
    | [] => pure ()
  return (fields.push (String.ofList cur.reverse)).toList

def readTable (root : System.FilePath) (file : String) : M (List Row) := do
  let text ← IO.FS.readFile (root / file)
  let lines := (text.splitOn "\n").map fun l => if l.endsWith "\r" then (l.dropEnd 1).toString else l
  let lines := lines.filter (!·.isEmpty)
  let split (l : String) := if file.endsWith ".tsv" then l.splitOn "\t" else csvFields l
  let header :: rows := lines | throw s!"{file}: empty table"
  let keys := split header
  rows.mapM fun l => do
    let vals := split l
    unless vals.length == keys.length do throw s!"{file}: wrong number of fields"
    return keys.zip vals

def keyOf (r : Row) (fields : List String) : M (List String) := fields.mapM r.get

/-- Rows by key, rejecting duplicate keys as the Python `index` does. -/
def index (rows : List Row) (fields : List String) : M (List (List String × Row)) := do
  let keyed ← rows.mapM fun r => do return (← keyOf r fields, r)
  require ((keyed.map (·.1)).eraseDups.length == keyed.length) s!"Duplicate key {fields}"
  return keyed

def lookupKey (table : List (List String × Row)) (k : List String) : Option Row := table.lookup k

def jstr (j : Lean.Json) (k : String) : M String := liftE (j.getObjVal? k >>= (·.getStr?))

def jarr (j : Lean.Json) (k : String) : M (List Lean.Json) :=
  liftE (do return (← (← j.getObjVal? k).getArr?).toList)

def questions (root : System.FilePath) : M (List J) := do
  let text ← IO.FS.readFile (root / "docs/claims.json")
  let topics ← liftE (do return (← (← Lean.Json.parse text).getArr?).toList)
  let scores ← readTable root "docs/claim-scores.csv"
  let trials ← readTable root "docs/claim-holdouts.csv"
  let scored ← index scores ["family", "split"]
  let mut evidence : List (String × Lean.Json) := []
  for t in topics do
    for r in ← jarr t "records" do
      evidence := evidence ++ [(← jstr r "id", r)]
  require ((evidence.map (·.1)).eraseDups.length == evidence.length) "Duplicate key [id]"
  require (topics.length == 7 && evidence.length == 53) "Claim catalog changed"
  topics.mapM fun topic => do
    let ids ← (← jarr topic "records").mapM (jstr · "id")
    let tests ← (← jarr topic "tests").mapM fun test => do
      let cells ← liftE (do (← test.getArr?).toList.mapM (·.getStr?))
      let some summary := lookupKey scored [cells[0]!, cells[3]!] | throw "Missing question score"
      require (summary.map (·.2) == cells) "Stale question scores"
      let held := trials.filter fun r =>
        (r.lookup "family", r.lookup "split") == (some cells[0]!, some cells[3]!)
      require (some held.length == (← summary.get "n_test").toNat?) "Missing trial"
      for r in held do
        let cohort ← r.get "excluded_cohort"
        let id ← r.get "evidence_id"
        require (ids.contains id && !((← r.get "training_cohorts").splitOn " / ").contains cohort)
          "Invalid evidence link or exclusion"
        let some e := evidence.lookup id | throw "Unknown evidence"
        require ((← jstr e "cohort") == cohort) "Cohort mismatch"
      return J.obj [("summary", summary.json), ("excluded", .arr (held.map Row.json))]
    return J.obj [("title", .str (← jstr topic "title")), ("conclusion", .str (← jstr topic "answer")),
      ("assumptions", .str (← jstr topic "limit")), ("unanswered", .str (← jstr topic "gap")),
      ("registry_ids", .arr (ids.map .str)), ("transfer_tests", .arr tests),
      ("checks_passed", .arr ([
        "unique evidence IDs", "matched score rows", "excluded cohort absent from training"].map .str))]

def registryPath := "data/curated/studies/mediation-paths.tsv"

def pathways (root : System.FilePath) : M (List J) := do
  let key := ["study", "contrast", "day_m", "day_y", "mediator", "outcome"]
  let registry ← index (← readTable root registryPath) key
  let fits ← index (← readTable root "docs/mediation-sequential.csv") key
  let screen ← index (← readTable root "docs/mediation-screen.csv") key
  let tests ← index (← readTable root "docs/mediation-transport.csv") ("test" :: key.drop 1)
  let papers ← readTable root "docs/mediation-papers.csv"
  let keys (t : List (List String × Row)) := t.map (·.1)
  -- Python compares dictionary keys as sets.
  require (registry.length == 94 && fits.length == 94 && screen.length == 94 &&
    (keys registry).all (keys fits).contains && (keys registry).all (keys screen).contains)
    "Path family changed"
  require (tests.length == 24 && (keys tests).all (keys registry).contains) "Unmatched excluded forecast"
  registry.mapM fun (k, row) => do
    let some fit := lookupKey fits k | throw "Path family changed"
    let some audit := lookupKey screen k | throw "Path family changed"
    let used := ((← fit.get "used_active").toNat?.getD 0) + ((← fit.get "used_reference").toNat?.getD 0)
    require (some used == (← audit.get "n").toNat?) "Case mismatch"
    let mut checks := ["unique path in registry, fit and screen", "complete-case count agrees"]
    let held := lookupKey tests k
    if let some h := held then
      require (!((← h.get "train").splitOn "+").contains (← h.get "test")) "Study leakage"
      checks := checks ++ ["test study absent from listed training studies"]
    let statuses ← (papers.filterM fun r => do
      return (← r.get "study") == k[0]! && (← r.get "status") != "match")
    let mut flags := ((← statuses.mapM (·.get "status")).eraseDups).mergeSort
      (fun a b => decide (a ≤ b))
    if (← audit.get "timing_flag") == "1" then flags := flags ++ ["uncertain CGM window"]
    if (← audit.get "no_overlap") == "1" then flags := flags ++ ["disjoint arm ranges"]
    let by005 := (← value (← audit.get "by_adjusted")) ≤ 1/20
    let int (s : String) : M J := do
      let some n := s.toInt? | throw s!"Not an integer: {s}"
      return .int n
    return J.obj [("registry_row", row.json),
      ("indirect_log_change", ← float (← fit.get "indirect")),
      ("rho_zero", ← float (← fit.get "rho_zero")),
      ("complete", ← int (← audit.get "n")), ("roster", ← int (← audit.get "roster")),
      ("study_and_path_flags", .arr (flags.map .str)), ("checks_passed", .arr (checks.map .str)),
      ("by_adjusted", ← float (← audit.get "by_adjusted")),
      ("bh_adjusted", ← float (← audit.get "bh_adjusted")),
      ("passes_by_005", .bool by005),
      ("observable_forecast", match held with | some h => h.json | none => .null),
      ("forecast_scope", .str (if held.isSome then "Measured outcome only" else "No matching transport test"))]

def ranges (root : System.FilePath) : M (List J) := do
  let source ← readTable root "docs/uncertainty-tissue.csv"
  let fields := ["target", "split", "study", "arm", "visit"]
  let grid (g : String) := index (source.filter (·.lookup "grid" == some g)) fields
  let primary ← grid "primary"
  let wide ← grid "wide"
  require (source.length == 44 && primary.length == wide.length &&
    (primary.map (·.1)).all (wide.map (·.1)).contains) "Missing rate grid"
  primary.mapM fun (k, row) => do
    let mut result := []
    for (name, table) in [("primary", primary), ("wide", wide)] do
      let some r := lookupKey table k | throw "Missing rate grid"
      require ((← r.get "observed", ← r.get "years") == (← row.get "observed", ← row.get "years"))
        "Unpaired observations"
      let texts ← ["grid_lo", "plausible_lo", "plausible_hi", "grid_hi"].mapM r.get
      let b ← texts.mapM value
      require (b[0]! ≤ b[1]! && b[1]! ≤ b[2]! && b[2]! ≤ b[3]!) "Rate ranges not nested"
      let observed ← value (← row.get "observed")
      result := result ++ [(name, J.obj [
        ("all", .arr [← float texts[0]!, ← float texts[3]!]),
        ("near", .arr [← float texts[1]!, ← float texts[2]!]),
        ("inside_all", .bool (b[0]! ≤ observed && observed ≤ b[3]!))])]
    return J.obj [("registry_row", .obj (fields.zip k |>.map fun (f, v) => (f, .str v))),
      ("years", ← float (← row.get "years")), ("observed", ← float (← row.get "observed")),
      ("rate_ranges", .obj result),
      ("checks_passed", .arr (["matched observed change and follow-up",
        "near range inside full grid"].map .str))]

/-- Prepared tables whose digests are recorded but which are not in the repository. -/
def private_ : List String :=
  ["mediation/panel", "mediation/breakfast-late", "mediation/bath-paee", "mediation-extra/edinburgh",
   "causal-diet/framingham", "causal-crossover/panel", "feeding/panel"].map (s!"data/build/{·}.tsv")

def files : List (String × List String) := [
  ("questions", ["NutriForm/ClaimLibrary.lean", "NutriForm/ClaimGuides.lean",
    "NutriForm/Validation/ClaimTransfer.lean", "docs/claims.json",
    "docs/claim-holdouts.csv", "docs/claim-scores.csv", "docs/claim-models.csv"]),
  ("mediation", [registryPath, "data/curated/studies/mediation-replication.tsv",
    "data/curated/studies/mediation-fit.tsv", "docs/MEDIATION_PLAN.md",
    "NutriForm/Validation/SequentialMediation.lean", "NutriForm/Validation/MediationTransport.lean",
    "NutriForm/Validation/MediationScreen.lean", "NutriForm/Validation/DecimalFormat.lean",
    "NutriForm/Records.lean",
    "scripts/prepare_mediation.py", "scripts/mediation_screen.py", "scripts/mediation_power.py",
    "scripts/mediation_papers.py", "scripts/prepare_paper_checks.py",
    "docs/mediation-sequential.csv", "docs/mediation-screen.csv",
    "docs/mediation-papers.csv", "docs/mediation-transport.csv"] ++ private_),
  ("tissue", ["NutriForm/Insulin/Artery.lean", "NutriForm/Validation/Artery.lean",
    "NutriForm/Validation/SerialPlaque.lean", "NutriForm/Validation/TissueKinetics.lean",
    "NutriForm/Validation/TissueUncertainty.lean", "docs/uncertainty-tissue.csv"])]

def snapshot (root : System.FilePath) (revision : String) (privateDigests : List (String × String)) :
    M J := do
  let digests ← files.mapM fun (area, fs) => do
    let entries ← fs.mapM fun (f : String) => do
      if private_.contains f then
        let some d := privateDigests.lookup f | throw s!"Missing digest for {f}"
        return (f, J.str d)
      return (f, J.str (← NutriForm.Hash.fileDigest (root / f)))
    return (area, J.obj entries)
  return J.obj [("analysis_commit", .str revision), ("schema", .int 1),
    ("questions", .obj [("assumptions",
      .str "Tests apply to matched endpoints only. Narrative scope can be broader."),
      ("records", .arr (← questions root))]),
    ("mediation", .obj [("assumptions",
      .str "Exploratory at rho=0. Linear Gaussian errors for the component tests. Causal interpretation also requires support, consistency, correct timing and no residual mediator-outcome confounding."),
      ("records", .arr (← pathways root))]),
    ("tissue", .obj [("assumptions",
      .str "Measured exposure, paired rate changes and refitted scale. Angles in degrees, cap in micrometres. No fitted event hazard."),
      ("records", .arr (← ranges root))]),
    ("sha256", .obj digests)]

def git (root : System.FilePath) (args : Array String) : IO String := do
  let out ← IO.Process.output { cmd := "git", args := #["-C", root.toString] ++ args }
  unless out.exitCode == 0 do throw (IO.userError s!"git {args}: {out.stderr}")
  return out.stdout.trimAscii.toString

def archivedPrivate (root : System.FilePath) : M (List (String × String)) := do
  let text ← IO.FS.readFile (root / "docs/conclusion-records.json")
  let mediation ← liftE (do (← (← Lean.Json.parse text).getObjVal? "sha256").getObjVal? "mediation")
  private_.mapM fun f => do return (f, ← liftE (mediation.getObjVal? f >>= (·.getStr?)))

def run (args : List String) : IO UInt32 := do
  let root := (← NutriForm.Paths.root).parent.getD "."
  let rec parse (xs : List String) (commit : Option String) (fromArchive : Bool) :
      Option (Option String × Bool) :=
    match xs with
    | [] => some (commit, fromArchive)
    | "--commit" :: c :: rest => parse rest (some c) fromArchive
    | "--private-from-archive" :: rest => parse rest commit true
    | _ => none
  let some (commit, fromArchive) := parse args none false | do
    IO.eprintln "nutriform records [--commit SHA] [--private-from-archive]"
    return 2
  let work : M J := do
    let revision ← match commit with
      | some c => pure c
      | none => do
        let tracked := (files.flatMap (·.2)).filter (!private_.contains ·)
        let dirty ← git root (#["status", "--porcelain", "--"] ++ tracked.toArray)
        unless dirty.isEmpty do throw "Commit analysis inputs before freezing results"
        git root #["rev-parse", "HEAD"]
    let digests ← if fromArchive then archivedPrivate root
      else private_.mapM fun (f : String) => do return (f, ← NutriForm.Hash.fileDigest (root / f))
    snapshot root revision digests
  match ← work.run with
  | .error msg => IO.eprintln s!"records: {msg}"; return 1
  | .ok j => IO.println (render j); return 0

end NutriForm.Records
