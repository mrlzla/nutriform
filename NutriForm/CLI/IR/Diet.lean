module
public import NutriForm.CLI.IR.Core
public import NutriForm.Insulin.Calibration

public section
open NutriForm
namespace CLI.IR
open NutriForm.Insulin

namespace Diet
open Feeding

def names : Arm → String
  | .glucose => "glucose"
  | .saturated => "saturated fat"
  | .unsaturated => "unsaturated fat"
  | .sugars => "mixed sugars"

def armsAt (kcal : Rat) : List (String × Packet) :=
  arms.map fun arm => (names arm, arm.packet kcal)

def models : List (String × Option Routing) :=
  [("release", Luukkonen.fitted 1), ("split", Luukkonen.fitted (1/2)),
    ("equal liver", some equalLiver)]

def runBlock (days : Nat) (surplus : Rat) (packets : List (String × Packet)) : IO UInt32 := do
  let some (_, first) := packets.head? | do
    IO.eprintln "Provide at least one test-food packet for the feeding block."
    return 1
  unless days > 0 ∧ first.valid ∧ 0 ≤ surplus ∧ surplus ≤ first.energy do
    IO.eprintln "Require positive days and packet energy, nonnegative grams and net surplus from zero to packet kcal/day."
    return 1
  IO.println s!"{days} days · {fmt first.energy} kcal/day in test foods · {fmt surplus} kcal/day net surplus."
  IO.println "Synthetic projections at clamp insulin 40 µU/mL. Differences are relative to the reference stores."
  IO.println "Secretion in pmol/L/min, insulin in pmol/L. Lipolysis and retained de novo lipogenesis (DNL) in kcal/day."
  for (label, p) in packets do
    IO.println s!"\n{label} | g/day — glucose {fmt p.glucose}, SFA {fmt p.saturated}, unsaturated {fmt p.unsaturated}, mixed sugars {fmt p.sugars}"
    for (title, fit) in models do
      let some r := fit | do
        IO.eprintln "The source targets do not admit this routing model."
        return 1
      let some x := feed pancreas r baseline p surplus days 40 | do
        IO.eprintln "Invalid inputs or exhausted tissue pool. This constant-flow block is outside model scope."
        return 1
      let f := x.flows
      IO.println s!"  {title} | secretion {fmt f.secretion} | insulin {fmt f.insulin} | lipolysis {fmt f.released} | DNL {fmt f.dnl}"
      IO.println s!"    Δ stores (kcal) adipose {fmt (x.pools.adipose-baseline.adipose)}, liver {fmt (x.pools.liver-baseline.liver)} ({fmt (liverChange x.pools)}%), muscle {fmt (x.pools.muscle-baseline.muscle)}"
      IO.println s!"    K50 liver/peripheral {fmt x.k.hepatic}/{fmt x.k.peripheral} µU/mL | {describe x.clamp} mg/kg/min"
  IO.println "\nRelease and split reproduce the same training endpoints. Equal liver ignores composition for liver retention."
  IO.println "Tissue K50 shifts and glucose fluxes are illustrative. No individual or dietary ranking follows."
  return 0

def fitReport (error : Rat) : IO UInt32 := do
  if error < 0 then
    IO.eprintln "The absolute error bound must be nonnegative."
    return 1
  let t := Luukkonen.observed
  IO.println "Luukkonen et al. (PMID 29844096), 21 days, 1000 extra kcal/day. Assume full retention."
  IO.println "Relative liver-fat changes in order of saturated-rich, unsaturated-rich and mixed-sugar arms."
  IO.println s!"Published {t.satChange}%, {t.unsatChange}%, {t.sugarsChange}%. No pure glucose arm."
  for (title, fit) in models do
    let some r := fit | do
      IO.eprintln s!"The Luukkonen targets do not admit the {title} routing model."
      return 1
    let some y := Luukkonen.replay r | do
      IO.eprintln s!"Cannot replay the Luukkonen feeding arms with the {title} routing model."
      return 1
    IO.println s!"  {title} | {fmt y.satChange}%, {fmt y.unsatChange}%, {fmt y.sugarsChange}%"
  IO.println s!"Can a common fat-arm change fit within ±{fmt error} percentage points of each result?"
  IO.println (if Luukkonen.commonCompatible error then "Yes, both ranges include 35%." else
    "No, a common prediction needs at least 20 percentage points of error per arm.")
  IO.println "This sensitivity bound is stipulated. In-sample agreement does not validate the mechanisms."
  return 0

def transfer (kcal : Rat) : IO UInt32 := do
  if kcal ≤ 0 then
    IO.eprintln "The glucose packet must have positive energy."
    return 1
  IO.println s!"Pure glucose for 14 days at {fmt kcal} kcal/day, assuming full retention."
  IO.println s!"Johnston et al. (PMID 23872500) reported an absolute liver TAG rise of {fmt Johnston.reportedAbsoluteChange} percentage points."
  IO.println "Compare direction only. The supplied surplus is hypothetical. The model outputs relative changes."
  IO.println "The trial reported stable liver TAG on isocaloric feeding. Large maintenance shifts flag model limitations."
  for (title, share) in [("release", (1 : Rat)), ("split", (1/2 : Rat))] do
    let some y := Johnston.projection share kcal | do
      IO.eprintln s!"The {title} model could not project {kcal} kcal/day in the Johnston glucose overfeeding scenario."
      return 1
    let dir := if 0 < y then "rise" else if y = 0 then "unchanged" else "fall"
    let some r := Luukkonen.fitted share | do
      IO.eprintln s!"Cannot fit the Luukkonen {title} routing model for the Johnston transfer."
      return 1
    let some zeroNet := Luukkonen.predict r (Arm.glucose.packet kcal) 0 Johnston.days | do
      IO.eprintln "The maintenance projection exhausted a tissue pool."
      return 1
    let some cutoff := glucoseCutoff r | do
      IO.eprintln s!"Cannot compute the glucose retention cutoff for the {title} routing model."
      return 1
    IO.println s!"  {title} | maintenance {fmt zeroNet}% | overfeeding {fmt y}% ({dir})"
    IO.println s!"    Modeled liver lipid increases above {fmt cutoff} kcal/day if the whole packet is retained."
  IO.println "These are model properties, not clinical thresholds or intake targets. No causal effect on insulin resistance follows."
  return 0

end Diet

end CLI.IR
