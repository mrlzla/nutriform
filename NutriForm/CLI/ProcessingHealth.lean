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
    IO.eprintln "Run python3 scripts/prepare_oil_context.py and python3 scripts/prepare_processing_health.py."
    return 2
  let head :: rows := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return 2
  unless head == CLI.OilContext.header ++ "\tgrams\twaist\tapo\tcrp_mg_l\tglucose\tinsulin\ta1c\tsbp" do
    IO.eprintln "Unexpected panel columns"
    return 2
  let mut data := #[]
  for line in rows do
    let some r := parse line | do IO.eprintln s!"Invalid panel at line {data.size+2}"; return 2
    data := data.push r
  let some out := ProcessingCohort.report data | do IO.eprintln "Panel estimation failed"; return 1
  for line in out do IO.println line
  return 0

def validate (args : List String) : IO UInt32 := do
  if args == ["cohort"] then return ← cohort
  unless [[],["csv"],["rows"]].contains args do IO.eprintln help; return 2
  let some ss := Validation.ProcessingHealth.suites | return 1
  CLI.UPF.render ss args false

def scenario (args : List String) : Option Validation.ProcessingHealth.Scenario := do
  let days :: e :: a :: b :: t :: more := args | none
  let someDays ← days.toNat?
  let [k,x,y] ← [e,a,b].mapM parseRat | none
  let texture ← match t with
    | "harder" => some Food.Processing.Texture.harder
    | "same" => some .unchanged
    | "softer" => some .softer
    | _ => none
  let snack : Option Validation.ProcessingHealth.Snack ← match more with
    | [] => pure none
    | [f,z,m] => do
      let form ← match f with
        | "solid" => some ProcessingSatiety.Form.solid
        | "puree" => some .puree
        | "drink" => some .drink
        | _ => none
      pure (some ⟨form,← parseRat z,← m.toNat?⟩)
    | _ => none
  Validation.ProcessingHealth.project ⟨texture,x,y⟩ k someDays snack

def pathway (args : List String) : IO UInt32 := do
  let some s := scenario args | do IO.eprintln help; return 2
  IO.println "Experimental group changes. One altered meal each day, all other intake fixed. No joint validation."
  IO.println s!"Meal change {precise s.mealDelta} kcal, displaced by snack {precise s.displaced} kcal, net including snack {precise s.netDelta} kcal/day."
  IO.println s!"Linear Hall extrapolation. Weight {precise s.mass.weightKg} kg, fat {precise s.mass.fatKg} kg."
  IO.println s!"Weight-only sensitivity analysis. HOMA-IR {precise s.homa}, ApoB {precise s.apo} mg/dL, CRP {precise s.crp} mg/L."
  let some days := args.head?.bind String.toNat? | return 2
  let some comparison := AdaptiveProcessing.project days s.netDelta | return 2
  let m := comparison.adaptive
  IO.println s!"Adaptive comparison from maintenance. Weight {precise m.weightKg} kg, fat {precise m.fatKg} kg."
  let slope := fun f => ProcessingMarkers.slope (ProcessingMarkers.changes ProcessingMarkers.tay f)
  let some h := slope ProcessingMarkers.Panel.homa | return 1
  let some a := slope ProcessingMarkers.Panel.apo | return 1
  let some c := slope ProcessingMarkers.Panel.crp | return 1
  IO.println s!"Adaptive weight-only sensitivity analysis. HOMA-IR {precise (m.weightKg*h)}, ApoB {precise (m.weightKg*a)} mg/dL, CRP {precise (m.weightKg*c)} mg/L."
  IO.println "The linear weight rule overpredicted the longer UPF contrast. Neither chain estimates individual risk."
  return 0

end CLI.ProcessingHealth
