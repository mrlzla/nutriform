module
public import NutriForm.Validation.JointMediation
public import NutriForm.Validation.MediationTransport
public import NutriForm.Validation.MediationBridge
public import NutriForm.Validation.MediationWard
public import NutriForm.Validation.MediationClamp

@[expose] public section
namespace CLI.Mediation
open NutriForm.Validation
open MealHistory (scalar)

def help := "nutriform ir mediation sequential | joint | transport | bridge | ward\n" ++
  "nutriform ir mediation export-clamp (refresh aggregate surgery tables in the report directory)\n" ++
  "nutriform ir mediation sensitivity STUDY CONTRAST DAY_M MEDIATOR OUTCOME RHO"

def sensitivity (args : List String) : IO UInt32 := do
  let [s,c,d,m,y,r] := args | do IO.eprintln help; return 2
  let some rho := scalar r | return 2
  unless rho.abs < 1 do IO.eprintln "Use a residual correlation strictly between -1 and 1."; return 2
  let path := "docs/mediation-sequential.csv"
  unless ← System.FilePath.pathExists path do IO.eprintln "Check NUTRIFORM_DATA_ROOT."; return 2
  let header :: lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return 1
  unless header == SequentialMediation.outHeader do return 1
  let found := (lines.map (·.splitOn ",")).filter fun row =>
    row.take 3 == [s,c,d] && (row.drop 4).take 2 == [m,y]
  let [row] := found | do IO.eprintln "No unique study path. Check docs/mediation-sequential.csv."; return 2
  unless row.length == 22 do return 1
  let some [support,_,_,total,_,indirect,_,_,se,tipping,below,above] ←
      pure ((row.drop 10).mapM scalar) | return 1
  -- Recover a times the residual SD ratio from the symmetric stored probes.
  -- This interpolation is exact apart from the rounded aggregate inputs.
  let factor := (below-above)*(0.91 : Float).sqrt/0.6
  let shifted := indirect - factor*rho/(1-rho*rho).sqrt
  unless shifted.isFinite do return 2
  IO.println s!"{s} | {c} | {m} by day {d} → {y} at day {row[3]!} | groups {row[8]!} and {row[9]!}"
  IO.println s!"Log change contrast {total}. At rho 0 the modeled indirect component is {indirect} (jackknife SE {se})."
  IO.println s!"At assumed rho {rho} the indirect component is {shifted} and the direct component is {total-shifted}."
  IO.println s!"Mediator slope reaches zero at rho {tipping}. Fraction in the common arm range {support}."
  if support == 0 then IO.println "No observed mediator range overlap. This decomposition requires extrapolation."
  IO.println "Sensitivity analysis only. Assignment randomized the intervention, not the intermediate measurement."
  return 0

def run : List String → IO UInt32
  | ["sequential"] => SequentialMediation.run
  | ["joint"] => JointMediation.run
  | ["transport"] => MediationTransport.run
  | ["bridge"] => MediationBridge.run
  | ["ward"] => MediationWard.run
  | ["export-clamp"] => MediationClamp.run
  | "sensitivity" :: args => sensitivity args
  | [] | ["--help"] => do IO.println help; return 0
  | _ => do IO.eprintln help; return 2
end CLI.Mediation
