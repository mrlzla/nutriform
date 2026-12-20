module
public import NutriForm.Paths
public import NutriForm.CLI.Intervention
public import NutriForm.Validation.PancreasTransfer
public import NutriForm.Validation.SurgeryIR
public import NutriForm.Validation.SuppressionTransfer
public import NutriForm.Validation.FastingIR
public import NutriForm.Validation.TracerIR
public import NutriForm.Validation.ClampTransfer
public import NutriForm.Validation.ChallengeDynamics

@[expose] public section
namespace CLI.Physiology
open NutriForm.Validation Suppression SuppressionTransfer
open NutriForm.Insulin.OralRecovery
open MealHistory (scalar)

def help := CLI.Intervention.help ++ "\n" ++
  "nutriform ir physiology pancreas | export-surgery (refresh aggregate tables)\n" ++
  "nutriform ir physiology suppression | kinetics | fasting | tracer | disposal\n" ++
  "nutriform ir physiology export-clamp | export-peptide (regenerate aggregate files in the report directory)\n" ++
  "nutriform ir physiology calibrate | estimate G0 G30 G120 [INSULIN0]"

def heading := "source\tmodel\tn\tradius80\tcoefficients\tminimum_inputs\tmaximum_inputs"

def features (r : Inputs) : Array Float :=
  let g := r.glucose
  #[g.fasting,g.halfHour,g.twoHours] ++ r.homa.toList.toArray

def packed (xs : Array Float) := String.intercalate "," (xs.toList.map toString)

def calibrate : IO UInt32 := do
  let some rows ← load | return 2
  IO.println heading
  for held in [Study.hall,Study.metwally] do
    for m in [Model.recovery,Model.kinetic] do
      let paired := m == .kinetic
      let eligible := rows.filter fun p => p.study != held && (!paired || p.homa.isSome)
      let some train := eligible.mapM (fun p => do
        let x ← inputs p false 0.025
        return Case.mk p.study {x with homa := if paired then p.homa else none} p.sspg) | do
        IO.eprintln s!"Cannot compute {m.label} calibration inputs while holding out {held.label}. Check the oral glucose traces."
        return 1
      let some f := estimate train held m | do
        IO.eprintln s!"Cannot fit the {m.label} SSPG model while holding out {held.label}."
        return 1
      let observed := train.map fun r => features r.x
      let bounds := fun (op : Float → Float → Float) =>
        observed.foldl (fun v r => v.zipWith op r) observed[0]!
      let key := s!"{train[0]!.study.label}\t{m.label}\t{train.size}\t{f.radius}"
      IO.println s!"{key}\t{packed f.coef}\t{packed (bounds min)}\t{packed (bounds max)}"
  return 0

def input (args : List String) : Option Inputs := do
  let a :: b :: c :: rest := args | none
  let g : Curve := ⟨← scalar a,← scalar b,← scalar c⟩
  let fit ← identify g
  let h ← (match rest with
    | [] => some none
    | [s] => do
      let i ← scalar s
      guard (i > 0 && (i*g.fasting).isFinite)
      return some (g.fasting*i/405)
    | _ => none : Option (Option Float))
  return ⟨g,h,fit.recovery⟩

def unpack (s : String) : Option (Array Float) :=
  (s.splitOn ",").toArray.mapM scalar

def describe (x : Inputs) (m : Model) (source row : String) : Option String := do
  let [_,_,count,rad,coef,lo,hi] := row.splitOn "\t" | none
  let f ← unpack coef
  let lower ← unpack lo
  let upper ← unpack hi
  let v := features x
  let radius ← scalar rad
  guard (v.size == lower.size && lower.size == upper.size && radius > 0)
  let point ← predict m f x
  let outside := (v.zip lower).any (fun (a,b) => a < b) ||
    (v.zip upper).any (fun (a,b) => a > b)
  let note := if outside then " [outside source input range]" else ""
  let band := s!"[{point-radius}, {point+radius}]"
  return s!"{source} fit (n={count}) | estimated SSPG {point} mg/dL | nominal 80% band {band}{note}"

def scenario (args : List String) : IO UInt32 := do
  let some x := input args | do
    IO.eprintln "Use three glucose values above 0 and at most 600 mg/dL and, optionally, a positive fasting insulin value."
    IO.eprintln help
    return 2
  let file ← NutriForm.Paths.data "curated/studies/suppression.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing packaged SSPG coefficients. Check NUTRIFORM_DATA_ROOT."
    return 2
  let lines := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n"
  unless lines.head? == some heading do
    IO.eprintln s!"{file}:1: unexpected SSPG calibration columns"
    return 1
  let rows := lines.drop 1
  unless rows.length == 4 do
    IO.eprintln s!"{file}: expected four SSPG calibration records after the header"
    return 1
  let model := if x.homa.isSome then Model.kinetic else Model.recovery
  IO.println "75 g oral glucose test using venous glucose at 0, 30 and 120 min in mg/dL."
  if let some index := x.homa then IO.println s!"HOMA1-IR {index} using fasting insulin in µU/mL."
  for q in [0.010,0.025,0.050] do
    let some r := identify x.glucose q | do
      IO.eprintln s!"Cannot fit the glucose curve at an appearance rate of {q}/min."
      return 2
    let warning := if r.boundary then " [boundary fit]" else ""
    IO.println s!"Assumed appearance {q}/min | apparent recovery {r.recovery}/min{warning}"
  IO.println "Separate source fits at 0.025/min. Higher measured SSPG indicates more resistance under that protocol."
  for name in ["Hall","Metwally"] do
    let [(row,i)] := rows.zipIdx.filter (fun (line,_) => line.startsWith s!"{name}\t{model.label}\t") | do
      IO.eprintln s!"{file}: expected one {name} record for the {model.label} model"
      return 1
    let some message := describe x model name row | do
      IO.eprintln s!"{file}:{i+2}: invalid {name} {model.label} coefficients, input bounds or interval"
      return 1
    IO.println message
  IO.println "Research only. Protocols differ and intervals can miss or extend below zero. This cannot diagnose insulin resistance."
  return 0

def run (args : List String) : IO UInt32 :=
  match args with
  | ["pancreas"] => PancreasTransfer.run
  | ["export-surgery"] => SurgeryIR.run
  | "intervention" :: _ | "ward" :: _ | "adipose" :: _ | "expansion" :: _
  | "export-ectopic" :: _ | "export-lipids" :: _ | "intervention-fit" :: _
  | "followup" :: _ => CLI.Intervention.run args
  | ["suppression"] => SuppressionTransfer.run
  | ["kinetics"] => Suppression.run
  | ["fasting"] => FastingIR.run
  | ["tracer"] => TracerIR.run
  | ["disposal"] => TracerIR.run true
  | ["export-clamp"] => ClampTransfer.run
  | ["export-peptide"] => ChallengeDynamics.run
  | ["calibrate"] => calibrate
  | "estimate" :: args => scenario args
  | [] | ["--help"] => do IO.println help; return 0
  | _ => do IO.eprintln help; return 2

end CLI.Physiology
