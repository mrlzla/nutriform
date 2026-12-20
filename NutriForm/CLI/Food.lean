module
public import NutriForm.Food.Catalog
public import NutriForm.Food.Mechanisms
public import NutriForm.CLI.Pathways

@[expose] public section
namespace CLI.Food
open NutriForm.Food NutriForm.Insulin

def help := "nutriform food find TEXT [us|uk|jp|au]   or   nutriform food audit\n" ++
  "nutriform food show ID SIZE [vitamins|all|base|vitamin|fiber|mineral|polyphenol|amino|acid|fat]\n" ++
  "nutriform food compare ID SIZE ID SIZE [GROUP]\n" ++
  "nutriform food match ID ID SUGAR_G [GROUP]\n" ++
  "nutriform food meal GROUP ID SIZE [ID SIZE ...]\n" ++
  "nutriform food rules TEXT\n" ++
  "nutriform food process ID GRAMS [blend|water=GRAMS|remove-fiber=GRAMS|cook=CODE@YIELD_G] ...\n" ++
  "nutriform food bio ID SIZE | storage REDUCED_C_MG DAYS | challenge\n" ++
  "nutriform food isolate ID SIZE [KEY=COEFFICIENT ...]\n" ++
  "nutriform food probe ID SIZE whole|blend|juice|solution [KEY=COEFFICIENT ...]\n" ++
  "nutriform food course ID DAILY_SIZE FORM DAYS add|replace [KEY=COEFFICIENT ...]\n" ++
  "SIZE is grams except lab100, lab50, lab0 and labglu (mL). KEY or KEY*KEY coefficients are hypothetical per native unit or product of units."

def invalid : IO UInt32 := do IO.eprintln help; return 2

def error (msg : String) : IO UInt32 := do IO.eprintln msg; return 1

/-- Prefer exact finite decimals where a table gives sub-milligram amounts. -/
def decimal (x : Rat) : String := Id.run do
  let scale : Nat := 1000000
  if scale % x.den != 0 then
    if x.num.natAbs * 10000 < x.den then return toString x
    return IR.Pathways.precise x ++ " (rounded)"
  let n := x.num.natAbs * scale / x.den
  let sign := if x < 0 then "-" else ""
  let part := (((toString (scale + n%scale)).drop 1).dropEndWhile (· == '0')).toString
  return sign ++ toString (n / scale) ++ if part.isEmpty then "" else "." ++ part

def showQ : Quantity → String
  | .value x => decimal x
  | .estimate x => "≈" ++ decimal x
  | .below x => "<" ++ decimal x
  | .trace => "trace"
  | .undetected => "not detected"
  | .missing => "unknown"

def cell (q : Quantity) (u : Measure) :=
  if q == .missing || q == .trace || q == .undetected then showQ q
  else s!"{showQ q} {u.symbol}"

def card (p : Profile) : String :=
  let sizeUnit := if p.volume then "mL" else "g"
  s!"{p.id} · {p.title} · {decimal p.basis} {sizeUnit} · {p.source}"

def groups := ["vitamins","all","base","vitamin","fiber","mineral","polyphenol","amino","acid","fat"]

def brief := ["energy","water","protein","fat","total-carb","carb-uk","available","sugars",
  "glucose","fructose","sucrose","fiber","soluble","insoluble","potassium","calcium",
  "magnesium","iron","citric","malic","hesperidin","narirutin","hesperetin","naringenin",
  "quercetin","totalpoly"] ++ vitaminKeys

def keys (ps : List Profile) (group : String) : List String :=
  if group == "vitamins" then vitaminKeys
  else if group == "summary" then brief
  else ((ps.flatMap Profile.facts).filterMap fun f =>
    if (group == "all" || group == f.group) && f.amount != .missing then some f.key else none).eraseDups

def titleOf (ps : List Profile) (k : String) : String :=
  if vitaminKeys.contains k then keyLabel k
  else match ps.findSome? (fun p => p.find? k) with
    | some f => f.title
    | none => k

def display (ps : List Profile) (group : String) (meal : Bool := false) : IO UInt32 := do
  if !groups.contains group && group != "summary" then return ← invalid
  for p in ps do IO.println (card p)
  let cols := if meal then "meal" else String.intercalate " | "
    (ps.map fun p => if p.history.isEmpty then p.id else "processed")
  IO.println s!"key · component | {cols}"
  let mut count := 0
  for k in keys ps group do
    let some unit := ps.findSome? (fun p => (p.find? k).map Fact.unit) | do
      if group == "vitamins" then IO.println s!"{k} · {keyLabel k} | unknown for all"
      continue
    let amounts := ps.map (fun p => p.read k unit)
    if group != "vitamins" && amounts.all (· == .missing) then continue
    count := count + 1
    let values := amounts.map fun a => cell a unit
    if meal then
      let t := tally ps k unit
      let missing := if t.unknown > 0 then s!" (subtotal only, {t.unknown} unknown)" else ""
      let total := if t.estimated then Quantity.estimate t.subtotal else .value t.subtotal
      let result := if t.unknown == ps.length then "unknown" else cell total unit ++ missing
      IO.println s!"{k} · {titleOf ps k} | {result}"
    else
      IO.println (s!"{k} · {titleOf ps k} | " ++ String.intercalate " | " values)
  if count == 0 then IO.println "No quantified or trace entries in this selection."
  IO.println "Unknown is not zero. ≈ marks estimated or assumed entries. Related forms and totals may overlap."
  return 0

def portion (id size : String) : IO (Option Profile) := do
  let some x := parseRat size | return none
  let some p ← lookup id | return none
  return p.portion x

def failLookup := error "Unknown food, invalid table or nonpositive serving. Use food find TEXT."

def find (query : String) (tables : List String) : IO UInt32 := do
  let mut count := 0
  for table in tables do
    for line in ← readLines table do
      if line.startsWith "@" then continue
      let fields := line.splitOn "\t"
      let title := String.intercalate " · " (fields.take 3)
      if title.toLower.contains query.toLower then
        if count < 60 then IO.println title
        count := count + 1
  if tables.length > 1 then
    for id in assayIDs do
      let title := id ++ " · " ++ description id
      if title.toLower.contains query.toLower then
        IO.println title
        count := count + 1
  IO.println s!"{count} matches. Up to 60 database rows shown."
  return 0

def transform (initial : Profile) (steps : List String) : IO UInt32 := do
  let mut p := initial
  if p.volume then return ← error "Processing requires a gram-based batch."
  for op in steps do
    match op.splitOn "=" with
    | ["blend"] =>
      p := {p with history := p.history ++ ["blend (composition preserved)"]}
    | ["water",v] =>
      let some g := parseRat v | return ← invalid
      let some q := p.water g | return ← error "Require quantified water and enough remaining water and mass."
      p := q
    | ["remove-fiber",v] =>
      let some g := parseRat v | return ← invalid
      let some q := p.removeFiber g | return ← error "Require quantified fiber and enough remaining fiber and mass."
      p := q
    | ["cook",args] =>
      let [key,output] := args.splitOn "@" | return ← invalid
      let some g := parseRat output | return ← invalid
      let some rule ← processRow key | return ← error "Unknown USDA rule. Try food rules TEXT."
      let some q := p.process rule g | return ← error "Require a USDA food in the rule's food group and a positive yield."
      p := q
    | _ => return ← invalid
  IO.println ("Scenario · " ++ String.intercalate " → " p.history)
  IO.println "Quantities are for the entire batch. Cooking uses USDA category estimates, with user-supplied yield."
  if let some norm := p.portion 100 then
    for k in ["c","b1","b9","potassium","fiber"] do
      if let some f := norm.find? k then
        if f.amount != .missing then IO.println s!"After processing, per 100 g · {k} {cell f.amount f.unit}"
  return ← display [initial,p] "all"

def bio (p : Profile) : IO UInt32 := do
  IO.println (card p)
  let mg := fun k => (p.read k .mg).numeric
  let mcg := fun k => (p.read k .mcg).numeric
  let g := fun k => (p.read k .g).numeric
  if let some c := mg "c" then
    let f := vitaminCFraction c
    IO.println s!"C single-dose scenario · {number c} mg in, {IR.fmt (c*f)} mg available ({IR.fmt (100*f)}%)."
    IO.println "Illustrative ascorbate fit to 500 mg. Low food doses are an extrapolation."
  else IO.println "Vitamin C dose unknown or censored."
  if let some [r,b,a,c] := ["retinol","beta-carotene","n1108","n1120"].mapM mcg then
    IO.println s!"Recomputed vitamin A · {IR.fmt (retinolActivity r b a c)} µg RAE (food factors)."
  if let some [n,f] := ["n1187","folic-acid"].mapM mcg then
    IO.println s!"Recomputed folate · {IR.fmt (folateEquivalent n f)} µg DFE with food."
  if let some i := g "inulin" then
    let a := colonic i
    let t := systemic a
    IO.println s!"Inulin {number i} g · 12 h colonic acetate/propionate/butyrate (mmol): {IR.fmt a.acetate} / {IR.fmt a.propionate} / {IR.fmt a.butyrate}"
    IO.println s!"Assumed systemic appearance (mmol): {IR.fmt t.acetate} / {IR.fmt t.propionate} / {IR.fmt t.butyrate}"
  if let some [h,c,l] := ["hemicellulose","cellulose","lignin"].mapM g then
    if let some (x,y) := fiberFractions h c l then
      IO.println s!"Three fiber fractions only · modeled disappearance {IR.fmt x} g and remaining {IR.fmt y} g. No pectin included."
  if let some h := mg "hesperidin" then
    IO.println s!"Hesperidin {number h} mg · proportional plasma hesperetin peak proxy {IR.fmt (hesperetinPeak h)} µmol/L."
  IO.println "These are conditional calculations. Missing branches and clinical effects are not inferred."
  return 0

def challenge : IO UInt32 := do
  let some a ← lookup "lab100" | return ← failLookup
  let some b ← lookup "lab50" | return ← failLookup
  IO.println "Exploratory, within one trial. Attribute the full 100%-juice peak difference to one component at a time."
  IO.println "Assume zero marker in control. Change in glucose peak vs control (mg/dL)."
  IO.println s!"Training {IR.fmt (-Challenge.fullDrop)}. Target at 50% juice {IR.fmt (-Challenge.observedDrop)}."
  for k in ["fiber","hesperidin","narirutin","rutin","totalpoly","potassium","c"] do
    let some f := a.find? k | continue
    let some x := f.amount.numeric | continue
    let some coefficient := Challenge.coefficient x | continue
    let q := b.read k f.unit
    match q with
    | .below y =>
      let some pred := Challenge.prediction x y | continue
      IO.println s!"{k} · censored dose, predicted drop below {IR.fmt pred} mg/dL (rounded bound)"
    | _ =>
      let some y := q.numeric | continue
      let some pred := Challenge.prediction x y | continue
      IO.println s!"{k} · slope {IR.fmt (100*coefficient)}% per {f.unit.symbol}, predicted {IR.fmt (-pred)}, absolute error {IR.fmt (pred-Challenge.observedDrop).abs}"
  IO.println "These co-varying ingredients cannot be isolated by the calibration contrast."
  IO.println s!"Single-dose C check · 1250 mg predicted availability {IR.fmt (100*vitaminCFraction 1250)}% vs 49% reported."
  IO.println s!"Hesperidin check · 444 mg predicted peak {IR.fmt (hesperetinPeak 444)} µmol/L vs 1.28 reported."
  return 0

def formOf : String → Option Matrix.Form
  | "whole" => some .wholeFruit | "blend" => some .blendedFruit
  | "juice" => some .juice | "solution" => some .sugarSolution | _ => none

def termsFor (p : Profile) (xs : List String) : Option (List Term) := do
  let measured := fun (k : String) => do
    let f ← p.find? k
    guard ((p.read k f.unit).numeric.isSome && ![Measure.iu,.kcal,.kj].contains f.unit)
    return f.unit
  let terms ← xs.mapM fun pair => do
    let [label,v] := pair.splitOn "=" | none
    let c ← parseRat v
    match label.splitOn "*" with
    | [k] => return Term.mk k (← measured k) c none
    | [first,second] =>
      let (x,y) := if first < second then (first,second) else (second,first)
      return Term.mk x (← measured x) c (some (y, ← measured y))
    | _ => none
  guard ((terms.map Term.label).eraseDups.length == terms.length)
  return terms

/-- Matched sugar dose. Turn on exactly one family of user-specified terms
at a time. A zero contrast is a consequence of a missing coefficient, not
evidence that an ingredient is inactive. -/
def isolate (p : Profile) (opts : List String) : IO UInt32 := do
  let some terms := termsFor p opts | return ← error "Require quantified serving amounts and KEY=RATE."
  let some (dose,share) := sugarDose p | return ← error "Missing glucose, fructose or sucrose analysis."
  IO.println (card p)
  IO.println s!"Matched {decimal dose} g sugars. Fructose equivalent {IR.fmt (100*share)}%."
  IO.println "Scenario | first 30 min (g) | total by 120 min (g) | residual (g)"
  let mut runs : List (String × Matrix.Form × List Term) :=
    [("sugar solution",.sugarSolution,[]), ("whole structure",.wholeFruit,[]),
     ("blended structure",.blendedFruit,[]), ("juice",.juice,[])]
  for group in ["fiber","polyphenol","vitamin","mineral","acid","base","fat","amino","interactions"] do
    let subset := terms.filter fun t =>
      if t.partner.isSome then group == "interactions" else (p.find? t.key).any (fun f => f.group == group)
    unless subset.isEmpty do runs := runs ++ [("juice + " ++ group,.juice,subset)]
  unless terms.isEmpty do runs := runs ++ [("juice + all supplied terms",.juice,terms)]
  for (label,form,ts) in runs do
    let some a := curve p form dose ts | return ← invalid
    IO.println s!"{label} | {IR.fmt (a.bins.headD 0)} | {IR.fmt a.bins.sum} | {IR.fmt a.residual}"
  IO.println "Forms are timing scenarios. Only explicit coefficients change the ingredient effects."
  return 0

def probe (p : Profile) (form : Matrix.Form) (opts : List String) (course : Option (Nat × Drinks.Mode)) :
    IO UInt32 := do
  let some terms := termsFor p opts | return ← error "Coefficients require quantified mass amounts. Use KEY=RATE in the displayed unit."
  let some (food,dose) := p.toFood form terms | return ← error "Need quantified glucose, fructose and sucrose, with positive total."
  let some a := curve p form dose terms | return ← invalid
  if course.isSome then IO.println "Per serving, one third of the daily input"
  IO.println (card p)
  IO.println s!"Three sugars {IR.fmt dose} g, fructose equivalent {IR.fmt (100*food.fructoseShare)}%."
  IO.println s!"Absorption in 30-minute bins (g) {a.bins.map IR.fmt}, remaining {IR.fmt a.residual} g."
  for t in terms do
    let some effect := contribution p t | return ← invalid
    IO.println s!"Scenario · {t.label} changes uptake by {IR.fmt (-100*effect)} percentage points before clipping."
  if let some (duration,mode) := course then
    let some fit := NutriForm.Validation.Sugar.best.get | return ← error "Fit unavailable."
    let x : Integration.Day := {food, grams := dose*3, mode}
    let some endState := Integration.run fit.model (List.replicate duration x) | return ← error "Invalid simulation. Check replacement dose."
    IO.println s!"{duration} days, three equal servings/day. Sugar-only ledger. Liver lipid Δ {IR.fmt (Feeding.liverChange endState.body.tissue.lipid)}%, insulin signal {IR.fmt endState.body.tissue.insulin} pmol/L."
    IO.println s!"Energy residual {endState.body.total - Integration.initial.body.total - duration*x.net} kcal."
  IO.println "Only the three sugars supply energy here. Effects are hypothetical, with no default micronutrient coefficients."
  return 0

def renderRow (p : Profile) (facts : List Fact) : String :=
  let values := facts.map fun f =>
    if f.amount == .missing then "" else showQ f.amount
  String.intercalate "\t" [p.id, p.title, p.source, decimal p.basis, String.intercalate "," values]

def emit (p : Profile) (header : Bool) : IO Unit := do
  if header then
    for f in p.facts do
      IO.println (String.intercalate "\t" ["@",f.key,f.group,f.unit.symbol,
        if vitaminKeys.contains f.key then keyLabel f.key else f.title])
  IO.println (renderRow p p.facts)
  if let some matched := p.atSugars 25 then
    IO.println ("=" ++ renderRow matched matched.facts)

/-- Validate every record. Optional output for the offline viewer uses the
same serving-size logic as the command line, including qualified values. -/
def audit (exportRows : Bool) : IO UInt32 := do
  let mut count := 0
  let mut seen : Std.HashSet String := {}
  let mut units : Std.HashMap String Measure := {}
  for file in ["us.tsv","uk.tsv","jp.tsv","au.tsv"] do
    let mut cols : Array Fact := #[]
    let mut header := true
    for line in ← readLines file do
      if line.startsWith "@\t" then
        let some col := parseColumn line | return ← error s!"Bad column in {file}"
        if cols.any (fun f => f.key == col.key) then return ← error s!"Repeated key {col.key}"
        if let some u := units[col.key]? then
          if u != col.unit then return ← error s!"Incompatible units for {col.key}"
        units := units.insert col.key col.unit
        cols := cols.push col
      else
        let some p := parseRow file cols line | return ← error s!"Bad row {line.take 45}"
        if seen.contains p.id then return ← error s!"Duplicate {p.id}"
        seen := seen.insert p.id
        if exportRows then emit p header
        header := false
        count := count + 1
  for id in assayIDs do
    let some p ← assay id | return ← error s!"Bad assay {id}"
    if exportRows then emit p true
    count := count + 1
  if !exportRows then IO.println s!"Checked {count} food records and {units.size} national table keys."
  return 0

def main (args : List String) : IO UInt32 := do
  match args with
  | [] | ["--help"] => IO.println help; return 0
  | ["audit"] => audit false
  | ["export"] => audit true
  | ["find",q] => find q ["us.tsv","uk.tsv","jp.tsv","au.tsv"]
  | ["find",q,src] =>
    if !["us","uk","jp","au"].contains src then return ← invalid
    find q [src ++ ".tsv"]
  | ["rules",q] => find q ["retention.tsv"]
  | "show" :: id :: size :: rest =>
    let some p ← portion id size | return ← failLookup
    match rest with
    | [] => display [p] "summary"
    | [group] => display [p] group
    | _ => invalid
  | "compare" :: a :: x :: b :: y :: rest =>
    let some p ← portion a x | return ← failLookup
    let some q ← portion b y | return ← failLookup
    match rest with
    | [] => display [p,q] "summary"
    | [group] => display [p,q] group
    | _ => invalid
  | "match" :: first :: second :: grams :: tail =>
    let some g := parseRat grams | return ← invalid
    let some a ← lookup first | return ← failLookup
    let some b ← lookup second | return ← failLookup
    let some x := a.atSugars g | return ← error "Require quantified positive total sugars and a positive target."
    let some y := b.atSugars g | return ← error "Require quantified positive total sugars and a positive target."
    IO.println s!"Each serving supplies {decimal g} g reported total sugars. Other quantities may differ."
    match tail with
    | [] => display [x,y] "summary"
    | [group] => display [x,y] group
    | _ => invalid
  | "meal" :: group :: inputs =>
    let mut ps := []
    for i in [:inputs.length:2] do
      let some id := inputs[i]? | return ← invalid
      let some size := inputs[i+1]? | return ← invalid
      let some p ← portion id size | return ← failLookup
      ps := p :: ps
    if ps.isEmpty then return ← invalid
    display ps.reverse group true
  | "process" :: id :: size :: steps =>
    let some p ← portion id size | return ← failLookup
    if steps.isEmpty then return ← invalid
    transform p steps
  | ["bio",id,size] =>
    let some p ← portion id size | return ← failLookup
    bio p
  | ["storage",mg,n] =>
    let some x := parseRat mg | return ← invalid
    let some days := n.toNat? | return ← invalid
    if x < 0 || days > 35 then return ← error "Use nonnegative initial reduced ascorbate and 0–35 days."
    IO.println s!"Reduced vitamin C after {days} days · {IR.fmt (reducedAscorbate x days)} mg. Assumes 2% daily loss in opened juice."
    return 0
  | ["challenge"] => challenge
  | "isolate" :: id :: size :: opts =>
    let some p ← portion id size | return ← failLookup
    isolate p opts
  | "probe" :: id :: size :: shape :: opts =>
    let some p ← portion id size | return ← failLookup
    let some form := formOf shape | return ← invalid
    probe p form opts none
  | "course" :: id :: size :: shape :: n :: mode :: opts =>
    let some duration := n.toNat? | return ← invalid
    let some form := formOf shape | return ← invalid
    let some daily := parseRat size | return ← invalid
    let some p ← portion id (toString (daily/3)) | return ← failLookup
    let some action := (match mode with | "add" => some Drinks.Mode.add | "replace" => some .replace | _ => none) | return ← invalid
    if duration = 0 then return ← invalid
    probe p form opts (some (duration,action))
  | _ => invalid

end CLI.Food
