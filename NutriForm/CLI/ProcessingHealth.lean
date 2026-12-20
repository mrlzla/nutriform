module
public import NutriForm.Paths
public import NutriForm.CLI.UPF
public import NutriForm.Validation.AdaptiveProcessing
public import NutriForm.CLI.OilContext
public import NutriForm.Validation.ProcessingHealth
public import NutriForm.Validation.ProcessingCohort

@[expose] public section
namespace CLI.ProcessingHealth
open NutriForm NutriForm.Validation
open IR.Pathways (precise)

def help := "nutriform diet validate upf-health [csv|rows|cohort]\n" ++
  "nutriform diet upf pathway DAYS MEAL_KCAL REF_KCAL_PER_G NEW_KCAL_PER_G harder|same|softer [solid|puree|drink SNACK_KCAL MINUTES]"

def parse (line : String) : Option ProcessingCohort.Panel := do
  let (diet,extra) := (line.splitOn "\t").splitAt 35
  let d ← CLI.OilContext.parse (String.intercalate "\t" diet)
  let [g,w,a,c,x,i,h,b] ← extra.mapM CLI.VascularRisk.numeric | none
  guard (d.diabetes == 0 && [g,w,a,c,x,i,h,b].all (· > 0) && (x*i).isFinite)
  return ⟨d,g,w,a,c,x,i,h,b⟩

def cohort : IO UInt32 := do
  let path ← NutriForm.Paths.data "build/oil-context/health.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing processing-health panel. Run python3 scripts/prepare_oil_context.py and python3 scripts/prepare_processing_health.py."
    return 2
  let lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n"
  let header := CLI.OilContext.header ++ "\tgrams\twaist\tapo\tcrp_mg_l\tglucose\tinsulin\ta1c\tsbp"
  unless lines.head? == some header do
    IO.eprintln s!"{path}:1: unexpected processing-health panel columns"
    return 2
  let mut data := #[]
  for line in lines.drop 1 do
    let some r := parse line | do IO.eprintln s!"{path}:{data.size+2}: invalid processing-health record"; return 2
    data := data.push r
  let some out := ProcessingCohort.report data | do
    IO.eprintln s!"{path}: cannot estimate the processing-health models. Check cohort coverage and convergence."
    return 1
  for line in out do IO.println line
  return 0

def validate (args : List String) : IO UInt32 := do
  if args == ["cohort"] then return ← cohort
  unless [[],["csv"],["rows"]].contains args do IO.eprintln help; return 2
  let some ss := Validation.ProcessingHealth.suites | do
    IO.eprintln "Cannot assemble the processing-health benchmarks from the meal-intake, body-mass and marker fits."
    return 1
  CLI.UPF.render ss args false

def scenario (args : List String) : Except String (Nat × Validation.ProcessingHealth.Scenario) := do
  let d :: e :: a :: b :: t :: more := args | throw help
  let some days := d.toNat? | throw s!"Invalid day count '{d}'. Use 1–56 days."
  unless 1 ≤ days && days ≤ 56 do throw s!"Invalid day count '{d}'. Use 1–56 days."
  let some [k,x,y] := [e,a,b].mapM parseRat |
    throw "MEAL_KCAL, REF_KCAL_PER_G and NEW_KCAL_PER_G must be numbers."
  unless k > 0 && x > 0 && y > 0 do
    throw "Meal calories and both energy densities must be positive."
  let texture ← match t with
    | "harder" => pure Food.Processing.Texture.harder
    | "same" => pure .unchanged
    | "softer" => pure .softer
    | _ => throw s!"Invalid texture '{t}'. Use harder, same or softer."
  let snack : Option Validation.ProcessingHealth.Snack ← match more with
    | [] => pure none
    | [f,z,m] => do
      let form ← match f with
        | "solid" => pure ProcessingSatiety.Form.solid
        | "puree" => pure .puree
        | "drink" => pure .drink
        | _ => throw s!"Invalid snack form '{f}'. Use solid, puree or drink."
      let some kcal := parseRat z | throw s!"Invalid snack calories '{z}'."
      let some minutes := m.toNat? | throw s!"Invalid snack interval '{m}'. Use 15–120 minutes."
      unless kcal > 0 && 15 ≤ minutes && minutes ≤ 120 do
        throw "Snack calories must be positive and the interval must be 15–120 minutes."
      pure (some ⟨form,kcal,minutes⟩)
    | _ => throw help
  let some projection := Validation.ProcessingHealth.project ⟨texture,x,y⟩ k days snack |
    throw "Cannot project intake and marker changes for these meal and snack values."
  return (days,projection)

def pathway (args : List String) : IO UInt32 := do
  let spec := scenario args
  let .ok (days,s) := spec | do
    if let .error msg := spec then IO.eprintln msg
    return 2
  let some comparison := AdaptiveProcessing.project days s.netDelta | do
    IO.eprintln s!"Cannot project adaptive mass change over {days} days at {precise s.netDelta} kcal/day."
    return 2
  let slope := fun f => ProcessingMarkers.slope (ProcessingMarkers.changes ProcessingMarkers.tay f)
  let some h := slope ProcessingMarkers.Panel.homa | do IO.eprintln "Cannot estimate the Tay HOMA-IR slope."; return 1
  let some a := slope ProcessingMarkers.Panel.apo | do IO.eprintln "Cannot estimate the Tay ApoB slope."; return 1
  let some c := slope ProcessingMarkers.Panel.crp | do IO.eprintln "Cannot estimate the Tay CRP slope."; return 1
  IO.println "Experimental group changes. One altered meal each day, all other intake fixed. No joint validation."
  IO.println s!"Meal change {precise s.mealDelta} kcal, displaced by snack {precise s.displaced} kcal, net including snack {precise s.netDelta} kcal/day."
  IO.println s!"Linear Hall extrapolation. Weight {precise s.mass.weightKg} kg, fat {precise s.mass.fatKg} kg."
  IO.println s!"Weight-only sensitivity analysis. HOMA-IR {precise s.homa}, ApoB {precise s.apo} mg/dL, CRP {precise s.crp} mg/L."
  let m := comparison.adaptive
  IO.println s!"Adaptive comparison from maintenance. Weight {precise m.weightKg} kg, fat {precise m.fatKg} kg."
  IO.println s!"Adaptive weight-only sensitivity analysis. HOMA-IR {precise (m.weightKg*h)}, ApoB {precise (m.weightKg*a)} mg/dL, CRP {precise (m.weightKg*c)} mg/L."
  IO.println "The linear weight rule overpredicted the longer UPF contrast. Neither chain estimates individual risk."
  return 0

end CLI.ProcessingHealth
