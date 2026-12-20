module
public import NutriForm.Paths
public import NutriForm.Validation.InterventionWard
public import NutriForm.Validation.ExpansionIR
public import NutriForm.Validation.AdiposeLong
public import NutriForm.Validation.EctopicTransfer
public import NutriForm.Validation.LipidSignals

/-! Local comparison of frozen leave-one-study-out fits. No personal data
    is stored. The training range is a sensitivity check, not an interval. -/
@[expose] public section
namespace CLI.Intervention
open NutriForm.Validation InterventionIR

def header := "excluded\ttarget\tmodel\tcoefficients"
def choices := [Model.history,.diet,.adipose,.pancreas,.joint]

def calibrate : IO UInt32 := do
  let some rows ← load | return 2
  IO.println header
  for held in studies do
    let train := rows.filter (·.study != held)
    for t in targets do
      for m in choices do
        let some b := fit train held m t 10 | return 1
        let values := String.intercalate "," (b.toList.map toString)
        IO.println s!"{held}\t{t.label}\t{m.label}\t{values}"
  return 0

def readCoef (lines : List String) (s : String) (m : Model) (t : Target) :
    Option VascularRisk.Vec := do
  let [row] := lines.filter (·.startsWith s!"{s}\t{t.label}\t{m.label}\t") | none
  let [_,_,_,b] := row.splitOn "\t" | none
  (b.splitOn ",").toArray.mapM MealHistory.scalar

def forecast (history : History) (lines : List String) : Option (List String) := do
  let h :: body := lines | none
  guard (h == header && body.length == 45 && history.liver.isNone)
  let mut out := ["target,model,carry,exclude_UPF,exclude_LCLF,exclude_Bath"]
  for t in targets do
    for m in choices do
      let values ← studies.mapM fun s => do
        let b ← readCoef body s m t
        return toString (← predict m t b history)
      out := out ++ [String.intercalate "," ([t.label,m.label,toString (t.start history)] ++ values)]
  return out

def readLines (path : String) : IO (List String) := do
  return ((← IO.FS.readFile path).trimAscii.toString.splitOn "\n").map (·.trimAscii.toString)

def scenario (path : String) : IO UInt32 := do
  let file ← NutriForm.Paths.data "curated/studies/intervention-ir.tsv"
  unless (← System.FilePath.pathExists path) && (← System.FilePath.pathExists file) do
    IO.eprintln "Check the history path and the packaged model under NUTRIFORM_DATA_ROOT."
    return 2
  let [h,r] ← readLines path | do IO.eprintln "Use a header and one complete prior history."; return 2
  unless h == inputHeader do IO.eprintln s!"Expected {inputHeader}"; return 2
  let some x := parseHistory (r.splitOn "\t") | do IO.eprintln "Invalid values."; return 2
  let some table := forecast x (← readLines file) | do
    IO.eprintln "Use NA for liver in this three-study comparison. Check packaged fits."
    return 2
  IO.eprintln "Research scenarios from different training sets. Their spread is not a prediction interval. No treatment guidance."
  for line in table do IO.println line
  return 0

def help := "nutriform ir physiology intervention | ward | adipose | expansion\n" ++
  "nutriform ir physiology export-ectopic | export-lipids (refresh aggregate tables)\n" ++
  "nutriform ir physiology intervention-fit | followup HISTORY.tsv"

def run : List String → IO UInt32
  | ["intervention"] => InterventionIR.run
  | ["ward"] => InterventionWard.run
  | ["adipose"] => AdiposeLong.run
  | ["expansion"] => ExpansionIR.run
  | ["export-ectopic"] => EctopicTransfer.run
  | ["export-lipids"] => LipidSignals.run
  | ["intervention-fit"] => calibrate
  | ["followup",path] => scenario path
  | _ => do IO.eprintln help; return 2

end CLI.Intervention
