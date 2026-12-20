module
public import NutriForm.Validation.InputTable
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory

/-! Hall → Stanford CGMDB. This sensitivity check uses a separate release of
    the Precision Diets trial. Never pool its records with the Metwally export. -/
@[expose] public section
namespace NutriForm.Validation.FastingIR
open MealHistory (scalar mean)
open VascularRisk (Vec)

structure Lab where
  source : Bool
  id : Nat
  g : Float
  insulin : Float
  g120 : Float
  sspg : Float
  deriving Inhabited

def parse (source : Bool) (line : String) : Option (Option Lab) := do
  let fields := line.splitOn "\t"
  let [n,g,i,v,y] ← (if source then do
      let [n,_,_,v,y,_,g,i,_] := fields | none
      some [n,g,i,v,y]
    else some fields : Option (List String)) | none
  if source && i == "NA" then return none
  let [a,b,c,d] ← [g,i,v,y].mapM scalar | none
  guard ([a,b,c,d].all (· > 0))
  return some ⟨source,← n.toNat?,a,b,c,d⟩

def models : List (String × (Lab → Vec)) :=
  [("source_mean",fun _ => #[1]),
   ("fasting_glucose",fun r => #[1,Float.log r.g]),
   ("fasting_insulin",fun r => #[1,Float.log r.insulin]),
   ("homa",fun r => #[1,Float.log (r.g*r.insulin/405)]),
   ("glucose_120",fun r => #[1,r.g120/100]),
   ("homa_plus_120",fun r => #[1,Float.log (r.g*r.insulin/405),r.g120/100])]

def report (train test : Array Lab) : Option (Array String) := do
  guard (train.size == 35 && test.size == 38 && train.all (·.source) && test.all (!·.source))
  for rows in [train,test] do
    guard ((rows.map (·.id)).toList.eraseDups.length == rows.size)
  let mut out := #["train,test,train_n,test_n,model,mae_mg_dl,bias_mg_dl,gain_vs_mean,paired_se"]
  let base := mean (train.map (·.sspg))
  for (name,features) in models do
    let fit ← VerifiedLinear.fit (train.map fun r => ⟨features r,r.sspg,1⟩) 0.000001
    let err := test.map fun r => (fit.zipWith (· * ·) (features r)).sum-r.sspg
    let gain := test.zipWith (fun r e => (base-r.sspg).abs-e.abs) err
    let avg := mean gain
    let n := Float.ofNat gain.size
    let se := ((gain.map fun v => (v-avg)*(v-avg)).sum/(n*(n-1))).sqrt
    out := out.push s!"Hall,CGMDB,{train.size},{test.size},{name},{mean (err.map Float.abs)},{mean err},{avg},{se}"
  return out

def loadFile (path heading : String) (source : Bool) : IO (Option (Array Lab)) := do
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Prepare Hall and CGMDB using scripts/prepare_hall_ir.py and scripts/prepare_cgmdb_ir.py."
    return none
  let some data ← InputTable.read path heading (parse source) "invalid fasting measurements or participant ID"
    | return none
  return some (data.filterMap id)

def run : IO UInt32 := do
  let some train ← loadFile (← NutriForm.Paths.data "build/physiology/hall.tsv")
    "person\tg0\tg30\tg120\tsspg\tinsulin0\tfasting_g\tfasting_i\tgap_days" true | return 2
  let some test ← loadFile (← NutriForm.Paths.data "build/stanford-ir/cgmdb.tsv")
    "person\tfasting_g\tfasting_i\tg120\tsspg" false | return 2
  let some rows := report train test | do
    IO.eprintln "Fasting transfer requires 35 distinct Hall and 38 CGMDB observations and a verified ridge fit."
    return 1
  for r in rows do IO.println r
  return 0

end NutriForm.Validation.FastingIR
