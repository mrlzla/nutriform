module
public import NutriForm.Paths
public import NutriForm.Validation.ContextTransfer
public import NutriForm.Food.Catalog

/-! Local meal alternatives. No participant archives are needed for replay.
    Alternatives are evaluated from the same history without updating it. -/
@[expose] public section
namespace CLI.MealOptions
open NutriForm NutriForm.Validation MealContext
open PersonalTransfer (Target Fit)
open PersonalGlucose (Input Outcome)

def inputHeader := "case\tminute\tclock\tpre\ttrend\trecipe\tcarbs\tprotein\tfat\tfiber\texercise_minutes\tsleep\tgap_minutes\tbolus\tchange\tpeak"

def formatModel (target : Target) (c : Calibration) : String :=
  String.intercalate "\t" ([target.label,c.block.label] ++ (c.center ++ c.beta).toList.map toString)

def fitted (data : Panel) (target : Target) : Option (List Calibration) := do
  let f ← PersonalTransfer.fit (data.map Row.old) "deployment" target
  let rows ← training data target f "deployment"
  let models ← blocks.mapM fun block => calibrate rows block "deployment"
  let food := models.filter (·.block == .mixture)
  let single := data.filter (·.old.study == "CGMacros")
  let residuals := (← ContextTransfer.replay target single f food).map
    (fun p => Sample.mk p.row (p.observed-p.prediction))
  return models ++ [← calibrate residuals .fiber "deployment"]

def exportModels : IO UInt32 := do
  let some data ← ContextTransfer.load | return 2
  for t in [Target.average,.peak] do
    let some ms := fitted data t | do
      IO.eprintln s!"Cannot calibrate the {t.label} meal-context model. Check that the input covers its meal and participant groups."
      return 1
    for m in ms do IO.println (formatModel t m)
  return 0

def readModels (file : String) (lines : List String) (t : Target) : Except String (List Calibration) := do
  let rows := lines.zipIdx.filter fun (line,_) => line.startsWith (t.label ++ "\t")
  unless rows.length == 5 do throw s!"{file}: expected five meal-context records for {t.label}"
  (blocks ++ [Block.fiber]).mapM fun b => do
    let [(line,i)] := rows.filter (fun (line,_) => line.startsWith (t.label ++ "\t" ++ b.label ++ "\t")) |
      throw s!"{file}: expected one {b.label} record for {t.label}"
    let problem := s!"{file}:{i+1}: expected {b.size*2} numeric {b.label} coefficients for {t.label}"
    let some values := ((line.splitOn "\t").drop 2).mapM MealHistory.scalar | throw problem
    unless values.length == b.size*2 do throw problem
    return ⟨b,(values.take b.size).toArray,(values.drop b.size).toArray⟩

structure Meal where
  name : String
  x : Input
  extra : Extra
  outcome : Option Outcome
  deriving Inhabited

def grams (items : List Food.Profile) (key : String) : Option Float := do
  let values ← items.mapM (fun p => (p.read key .g).numeric)
  let total := values.sum
  return Float.ofInt total.num / Float.ofNat total.den

/-- Only use total carbohydrate in grams, never silently substitute net
    carbohydrate, total sugars, or a zero for missing nutrient amounts. -/
def recipe (raw : String) : IO (Option (Float × Extra)) := do
  let mut items := []
  for part in raw.splitOn "+" do
    let [id,g] := part.splitOn "=" | return none
    let some size := parseRat g | return none
    let some p ← Food.lookup id | return none
    if p.volume then return none
    let some portion := p.portion size | return none
    items := portion :: items
  let some c := grams items "total-carb" | return none
  return some (c,⟨grams items "protein",grams items "fat",grams items "fiber",none,none⟩)

def parseInput (fields : List String) (amounts : Option (Float × Extra)) : Option Meal := do
  let [label,m,t,p,v,raw,c,prot,fat,fi,ex,sl,gap,dose,y,z] := fields | none
  guard (!label.isEmpty && label.toList.all (fun a => a.isAlphanum || a == '-' || a == '_' || a == ' ') &&
    label.toList.head?.any Char.isAlphanum)
  let (carbs,macros) ← if raw == "NA" then do
      guard amounts.isNone
      pure (← MealHistory.scalar c,← parseExtra [prot,fat,fi,"NA","NA"])
    else do
      guard ([c,prot,fat,fi].all (· == "NA"))
      amounts
  let extra := {macros with exercise := ← PersonalTransfer.optional ex, gap := ← PersonalTransfer.optional gap}
  let activity := extra.exercise.map fun n => if n ≥ 10 then 1.0 else 0.0
  let x := Input.mk (← m.toNat?) (← MealHistory.scalar p) (← MealHistory.scalar v)
    carbs (← t.toNat?) activity (← PersonalTransfer.optional sl) (← PersonalTransfer.optional dose)
  guard (x.valid && extra.valid)
  if y == "NA" && z == "NA" then return ⟨label,x,extra,none⟩
  let observed := Outcome.mk (← MealHistory.scalar y) (← MealHistory.scalar z)
  guard (observed.validFor x)
  return ⟨label,x,extra,some observed⟩

def parseMeal (line : String) : IO (Option Meal) := do
  let parts := line.splitOn "\t"
  let some raw := parts[5]? | return none
  let amounts ← if raw == "NA" then pure none else recipe raw
  return parseInput parts amounts

structure Session where
  combined : MealContext.Profile
  withFiber : MealContext.Profile
  source : Fit
  pastAbsolute : Float

def startSession (base : Fit) (all : List Calibration) : Option Session := do
  let combined ← start base (all.filter (·.block != .fiber))
  let withFiber ← start base (all.filter (fun m => m.block == .mixture || m.block == .fiber))
  return ⟨combined,withFiber,base,0⟩

def ingest (s : Session) (row : Meal) (observed : Float) : Option Session := do
  let prior ← s.combined.base.next row.x
  let combined ← learn s.combined row.x row.extra observed
  let withFiber ← learn s.withFiber row.x row.extra observed
  return ⟨combined,withFiber,s.source,s.pastAbsolute+(observed-prior.estimate).abs⟩

def present (f : Option Float) : String := (f.map toString).getD "NA"

def comparison (rows : Array Meal) (mean peak : Session) : Option (List String) := do
  let mut avg := mean
  let mut high := peak
  let mut lines := ["case,history,carbs_g,protein_g,fat_g,fiber_g,prior_mean,context_mean,prior_peak,context_peak,prior_mean_radius,prior_peak_radius,food_fiber_mean_internal,food_fiber_peak_internal"]
  let mut seen : List String := []
  for r in rows do
    if let some observed := r.outcome then
      guard seen.isEmpty
      avg ← ingest avg r observed.meanRise
      high ← ingest high r observed.peakRise
    else
      guard (!seen.contains r.name)
      seen := r.name :: seen
      let n := avg.combined.base.state.count
      let a ← predict avg.combined r.x r.extra
      let b ← predict high.combined r.x r.extra
      let radius := fun (s : Session) => if n == 0 then "NA" else
        toString (PersonalTransfer.personalRadius s.source n s.pastAbsolute)
      let fiber := fun (s : Session) => present (do
        guard (r.extra.fiber.isSome && r.extra.fat.isSome && r.extra.protein.isSome)
        let res ← predict s.withFiber r.x r.extra
        return res.added.estimate)
      let macros := [r.extra.protein,r.extra.fat,r.extra.fiber].map present
      let estimates := [a.base.estimate,a.added.estimate,b.base.estimate,b.added.estimate]
      guard (estimates.all Float.isFinite)
      lines := lines ++ [String.intercalate "," ([r.name,toString n,toString r.x.carbs] ++ macros ++
        estimates.map toString ++ [radius avg,radius high,fiber avg,fiber high])]
  guard (!seen.isEmpty)
  return lines

def run (path : String) (avg peak : Fit) : IO UInt32 := do
  let file ← NutriForm.Paths.data "curated/studies/meal-context.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing packaged meal-context model. Check NUTRIFORM_DATA_ROOT."
    return 2
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing local meal alternatives"
    return 2
  let saved := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n"
  let setup := fun t f => do
    let models ← readModels file saved t
    let some session := startSession f models | throw s!"{file}: cannot initialize the {t.label} meal-context model"
    return session
  let sessions := do return (← setup .average avg,← setup .peak peak)
  let .ok (a,b) := sessions | do
    if let .error msg := sessions then IO.eprintln msg
    return 1
  let lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n"
  unless (lines.head?.map (·.trimAscii.toString)) == some inputHeader do
    IO.eprintln s!"{path}:1: expected meal alternative columns {inputHeader}"
    return 2
  let mut records := #[]
  for line in lines.drop 1 do
    let some r ← parseMeal line.trimAscii.toString | do
      IO.eprintln s!"{path}:{records.size+2}: invalid meal or alternative. Use measured totals or an eligible recipe."
      return 2
    records := records.push r
  let some output := comparison records a b | do
    IO.eprintln s!"{path}: provide ordered history at least 120 minutes apart, then uniquely named alternatives."
    return 2
  for line in output do IO.println line
  IO.eprintln "Two-hour changes in mg/dL. Prior is the earlier personal model. Context is experimental and performed worse overall. The fiber model has only internal validation. Do not rank foods or adjust treatment from these estimates."
  return 0

end CLI.MealOptions
