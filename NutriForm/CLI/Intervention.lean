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
        let some b := fit train held m t 10 | do
          IO.eprintln s!"Cannot fit the {m.label} intervention model for {t.label} excluding {held}."
          return 1
        let values := String.intercalate "," (b.toList.map toString)
        IO.println s!"{held}\t{t.label}\t{m.label}\t{values}"
  return 0

def forecast (history : History) (file : String) (lines : List String) : Except String (List String) := do
  unless lines.head? == some header do throw s!"{file}:1: unexpected intervention fit columns"
  let body := lines.drop 1
  unless body.length == 45 do throw s!"{file}: expected 45 model records after the header"
  let mut out := ["target,model,carry,exclude_UPF,exclude_LCLF,exclude_Bath"]
  for t in targets do
    for m in choices do
      let values ← studies.mapM fun s => do
        let key := s!"{t.label} {m.label} fit excluding {s}"
        let [(row,i)] := body.zipIdx.filter (fun (line,_) => line.startsWith s!"{s}\t{t.label}\t{m.label}\t") |
          throw s!"{file}: expected one {key}"
        let problem := s!"{file}:{i+2}: invalid coefficients for the {key}"
        let [_,_,_,raw] := row.splitOn "\t" | throw problem
        let some b := (raw.splitOn ",").toArray.mapM MealHistory.scalar | throw problem
        let some y := predict m t b history |
          throw s!"{file}:{i+2}: the {key} could not predict from the supplied history"
        return toString y
      out := out ++ [String.intercalate "," ([t.label,m.label,toString (t.start history)] ++ values)]
  return out

def readLines (path : String) : IO (List String) := do
  return ((← IO.FS.readFile path).trimAscii.toString.splitOn "\n").map (·.trimAscii.toString)

def scenario (path : String) : IO UInt32 := do
  let file ← NutriForm.Paths.data "curated/studies/intervention-ir.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing intervention history"
    return 2
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing packaged intervention models. Check NUTRIFORM_DATA_ROOT."
    return 2
  let [h,r] ← readLines path | do IO.eprintln s!"{path}: expected a header and one complete prior history"; return 2
  unless h == inputHeader do IO.eprintln s!"{path}:1: expected intervention history columns {inputHeader}"; return 2
  let some x := parseHistory (r.splitOn "\t") | do IO.eprintln s!"{path}:2: invalid intervention history values"; return 2
  unless x.liver.isNone do
    IO.eprintln s!"{path}:2: use NA for liver in the three-study intervention comparison"
    return 2
  match forecast x file (← readLines file) with
  | .error msg => do IO.eprintln msg; return 2
  | .ok table =>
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
