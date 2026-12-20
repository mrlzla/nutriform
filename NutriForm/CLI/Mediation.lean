module
public import NutriForm.Paths
public import NutriForm.Validation.JointMediation
public import NutriForm.Validation.MediationTransport
public import NutriForm.Validation.MediationBridge
public import NutriForm.Validation.MediationWard
public import NutriForm.Validation.MediationClamp

@[expose] public section
namespace CLI.Mediation
open NutriForm.Validation
open MealHistory (scalar)

def help := "nutriform ir mediation sequential | calibrate | joint | transport | bridge | ward\n" ++
  "nutriform ir mediation export-clamp (refresh aggregate surgery tables in the report directory)\n" ++
  "nutriform ir mediation sensitivity STUDY CONTRAST DAY_M MEDIATOR OUTCOME RHO"

def sensitivity (args : List String) : IO UInt32 := do
  let [s,c,d,m,y,r] := args | do IO.eprintln help; return 2
  let some rho := scalar r | do IO.eprintln "Invalid residual correlation."; return 2
  unless rho.abs < 1 do IO.eprintln "Use a residual correlation strictly between -1 and 1."; return 2
  let path ← NutriForm.Paths.data "curated/studies/mediation-fit.tsv"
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
  let indirect := curve.a * curve.beta
  let tipping := curve.tipping
  let some shifted := curve.atRho rho | do IO.eprintln "Nonfinite sensitivity estimate."; return 1
  if rho.abs > 0.99 then
    IO.eprintln "Near ±1 the sensitivity curve is ill-conditioned. Small changes in rho can dominate the estimate."
  IO.println s!"{s} | {c} | {m} by day {d} → {y} at day {row[3]!} | groups {row[6]!} and {row[7]!}"
  IO.println s!"Log change contrast {total}. At rho 0 the modeled indirect component is {indirect} (jackknife SE {se})."
  IO.println s!"At assumed rho {r} the indirect component is {shifted} and the direct component is {total-shifted}."
  IO.println s!"Mediator slope reaches zero at rho {tipping}. Fraction in the common arm range {support}."
  if support == 0 then IO.println "No observed mediator range overlap. This decomposition requires extrapolation."
  IO.println "Sensitivity analysis only. Assignment randomized the intervention, not the intermediate measurement."
  return 0

def run : List String → IO UInt32
  | ["sequential"] => SequentialMediation.run false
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
