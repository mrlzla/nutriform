module
public import NutriForm.Validation.CertifiedLogistic
public import NutriForm.Validation.IncidentDiabetes
public import NutriForm.CLI.VascularRisk
public import NutriForm.CLI.Artery

/-! Audit the original fits and predictions. Output is buffered until every
    requested numerical check succeeds. Only aggregate values leave the host. -/
public section
namespace CLI.Logistic
open NutriForm.Validation
open NutriForm.Validation.VascularRisk (Row Score)
open NutriForm.Validation.Logistic (fit predict probabilityLimit)

def header := "source,test,years,model,train_n,test_n,events,coefficients,intercept_bound,slope_bound,probability_bound,auc,brier"

def audit (name : String) (train test : Array Row) (ridge := 1.0) : IO String := do
  let some f := fit train ridge | throw (IO.userError s!"{name}: fit or coefficient check failed")
  let some scores := test.mapM (fun r => do
    let y ← predict f r.x
    return Score.mk y (r.y == 1) r.w) | throw (IO.userError s!"{name}: probability check failed")
  let some auc := NutriForm.Validation.VascularRisk.auc scores | throw (IO.userError s!"{name}: AUC undefined")
  let brier := (scores.map fun s => s.w * IncidentDiabetes.brierLoss s).sum / (scores.map (·.w)).sum
  let bits := String.intercalate "+" (f.beta.toList.map fun b => toString b.toBits)
  let limits := s!"{f.bounds.interceptBound},{f.bounds.slope},{probabilityLimit}"
  return s!"{name},{train.size},{test.size},{scores.countP (·.event)},{bits},{limits},{auc},{brier}"

open IncidentDiabetes in
def diabetes : IO (Array String) := do
  let data ← load (← NutriForm.Paths.data "build/incident-diabetes/diabetes.tsv")
  let a := data.filter (fun p => p.sharedAge && p.cohort == .nhefs)
  let b := data.filter (fun p => p.sharedAge && p.cohort == .nlsy79)
  let mut out := #[header]
  for (names,src,test) in [("NHEFS,NLSY79",a,b),("NLSY79,NHEFS",b,a)] do
    for years in [7,5] do
      for (label,model) in [("constant",Model.constant),("demographics",.demographics),
          ("bmi",.bmi),("nonlinearBmi",.nonlinearBmi)] do
        out := out.push (← audit s!"{names},{years},{label}"
          (design src years model) (design test years model))
  return out

def vascular : IO (Array String) := do
  let path ← NutriForm.Paths.data "build/nhanes/vascular.tsv"
  let lines ← IO.FS.lines path
  unless lines[0]? == some CLI.VascularRisk.header do throw (IO.userError s!"{path}:1: unexpected header")
  let data ← (lines.extract 1 lines.size).mapIdxM fun i line => do
    let some r := CLI.VascularRisk.parse line | throw (IO.userError s!"{path}:{i+2}: invalid record")
    return r
  let (a,b) := CLI.VascularRisk.split {name := "heart"} data
  let mut out := #[header]
  for model in [NutriForm.Validation.VascularRisk.Model.basic,.apo,.context,.interactions] do
    let some train := NutriForm.Validation.VascularRisk.rows model a | throw (IO.userError "Invalid NHANES training features")
    let some test := NutriForm.Validation.VascularRisk.rows model b | throw (IO.userError "Invalid NHANES test features")
    out := out.push (← audit s!"NHANES_2007_10,NHANES_2011_14,5,{CLI.VascularRisk.name model}" train test)
  return out

open NutriForm.Validation.Artery in
def artery : IO (Array String) := do
  let events ← CLI.Artery.loadTable "events" (CLI.Artery.readMarker true)
  let mut out := #["source,model,train_n,test_n,coefficients,intercept_bound,slope_bound,probability_bound,concordance,pairs"]
  for source in ["CAC_pro","PLA_pro"] do
    let data ← CLI.Artery.loadTable source (CLI.Artery.readMarker false)
    for spec in [Spec.lipid,.both,.interaction,.coupled] do
      let name := (reprStr spec).splitOn "." |>.getLastD ""
      let some result := (do
        let rows ← data.mapM (markerFeatures spec)
        let f ← fit rows
        let test ← events.mapM (markerFeatures spec)
        let scores ← test.mapM fun r => predict f r.x
        let (c,n) ← concordance events scores
        let bits := String.intercalate "+" (f.beta.toList.map fun b => toString b.toBits)
        let limits := s!"{f.bounds.interceptBound},{f.bounds.slope},{probabilityLimit}"
        return s!"{source},{name},{data.size},{events.size},{bits},{limits},{c},{n}" : Option String)
        | throw (IO.userError s!"{source}, {name}: logistic certification or ranking failed")
      out := out.push result
  return out

def run (panel : String) : IO UInt32 := do
  let rows ← match panel with
    | "diabetes" => diabetes
    | "vascular" => vascular
    | "artery" => artery
    | _ => do IO.eprintln "Use logistic-certificates diabetes | vascular | artery"; return 2
  for line in rows do IO.println line
  return 0
end CLI.Logistic
