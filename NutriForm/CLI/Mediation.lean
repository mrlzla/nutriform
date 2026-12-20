module
public import NutriForm.Paths
public import NutriForm.Validation.JointMediation
public import NutriForm.Validation.MediationTransport
public import NutriForm.Validation.MediationBridge
public import NutriForm.Validation.MediationWard
public import NutriForm.Validation.MediationClamp
public import NutriForm.Validation.MediationScreen

@[expose] public section
namespace CLI.Mediation
open NutriForm.Validation
open Sensitivity (decimal)

def help := "nutriform ir mediation sequential | calibrate | certificates | screen | screen-bounds | joint | transport | bridge | ward\n" ++
  "nutriform ir mediation export-clamp (refresh aggregate surgery tables in the report directory)\n" ++
  "nutriform ir mediation sensitivity STUDY CONTRAST DAY_M MEDIATOR OUTCOME RHO"

def sensitivity (args : List String) : IO UInt32 := do
  let [s,c,d,m,y,r] := args | do IO.eprintln help; return 2
  let some rho := CLI.parseRat r | do IO.eprintln "Invalid residual correlation."; return 2
  unless -1 < rho && rho < 1 do IO.eprintln "Use a residual correlation strictly between -1 and 1."; return 2
  let path ← NutriForm.Paths.data "curated/studies/mediation-fit.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing packaged mediation fits. Check NUTRIFORM_DATA_ROOT."
    return 2
  let lines ← IO.FS.lines path
  unless lines[0]? == some SequentialMediation.modelHeader do
    IO.eprintln s!"{path}:1: unexpected sensitivity model header"
    return 1
  let mut found := #[]
  for i in [1:lines.size] do
    let row := lines[i]!.splitOn "\t"
    let some params := SequentialMediation.decode (row.drop 8) | do
      IO.eprintln s!"{path}:{i+1}: invalid sensitivity model parameters"
      return 1
    if row.take 3 == [s,c,d] && (row.drop 4).take 2 == [m,y] then
      found := found.push (row,params)
  let [(row,(curve,support,se))] := found.toList | do
    IO.eprintln "No unique study path. Check the study, contrast, day, mediator and outcome."
    return 2
  let total := curve.total
  let some base := curve.atRho 0 | do
    IO.eprintln s!"{path}: cannot evaluate the selected {s} {m} → {y} fit at zero correlation. Check the residual ratio and coefficients."
    return 1
  let some model := Sensitivity.fromFit curve.a curve.beta curve.total curve.residualRatio | do
    IO.eprintln s!"{path}: the selected {s} {m} → {y} fit has an invalid residual ratio or sensitivity coefficients."
    return 1
  let some tipping := Sensitivity.rounded 0 model.beta (model.beta*model.beta + model.ratio*model.ratio)
    | do
      IO.eprintln s!"{path}: cannot bound the correlation that reverses the {s} {m} → {y} mediator slope. Check the residual ratio and coefficients."
      return 1
  let some shifted := curve.atRho rho | do
    IO.eprintln s!"{path}: cannot evaluate the {s} {m} → {y} fit at the requested correlation. Try a correlation closer to zero and check the fitted coefficients."
    return 1
  if rho < -99/100 || rho > 99/100 then
    IO.eprintln "Near ±1 the sensitivity curve is ill-conditioned. Small changes in rho can dominate the estimate."
  IO.println s!"{s} | {c} | {m} by day {d} → {y} at day {row[3]!} | groups {row[6]!} and {row[7]!}"
  IO.println s!"Log change contrast {total}. At rho 0 the modeled indirect component is {decimal base.indirect} (jackknife SE {se})."
  IO.println s!"At assumed rho {r} the indirect component is {decimal shifted.indirect} and the direct component is {decimal shifted.direct}."
  IO.println s!"Mediator slope reaches zero at rho {decimal tipping}. Fraction in the common arm range {support}."
  if support == 0 then IO.println "No observed mediator range overlap. This decomposition requires extrapolation."
  IO.println "Sensitivity analysis only. Assignment randomized the intervention, not the intermediate measurement."
  return 0

def run : List String → IO UInt32
  | ["sequential"] => SequentialMediation.run false
  | ["certificates"] => SequentialMediation.certificates
  | ["screen"] => MediationScreen.run
  | ["screen-bounds"] => MediationScreen.runBounds
  | ["calibrate"] => SequentialMediation.run true
  | ["joint"] => JointMediation.run
  | ["transport"] => MediationTransport.run
  | ["bridge"] => MediationBridge.run
  | ["ward"] => MediationWard.run
  | ["export-clamp"] => MediationClamp.run
  | "sensitivity" :: args => sensitivity args
  | [] | ["--help"] => do IO.println help; return 0
  | _ => do IO.eprintln help; return 2
end CLI.Mediation
