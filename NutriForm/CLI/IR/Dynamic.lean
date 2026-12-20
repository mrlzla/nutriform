module
public import NutriForm.CLI.IR.Core
public import NutriForm.Validation.Holdout
public import NutriForm.Insulin.Dynamics

public section
open NutriForm
namespace CLI.IR
open NutriForm.Insulin

namespace Dynamic
open NutriForm.Insulin.Dynamics

def usage := "nutriform ir dynamic [trace|csv] DAYS CARB_G SFA_G UFA_G DEMAND [RECOVERY_DAYS] [MODE]\n" ++
  "Inputs are daily grams and nonprotein demand in kcal/day. Use no arguments for the comparison.\n" ++
  "Modes: full, fitted, fixed-insulin, fixed-target, no-export, low-capacity."

def settings : String → Option Settings
  | "full" => some standard
  | "fitted" => (Validation.fit 0).map Validation.Candidate.params
  | "fixed-insulin" => some {standard with feedback := 0}
  | "fixed-target" => some {standard with adaptation := 0}
  | "no-export" => some {standard with exportLimit := 0}
  | "low-capacity" => some {standard with glycogenCap := reference.glycogen}
  | _ => none

def header := "Synthetic dynamics · four six-hour steps/day · energy in kcal, insulin in pmol/L.\n" ++
  "Stores and insulin are end values. Oxidation, export and DNL are daily flows."

def line (label : String) (s : Summary) (duration : Rat) : String :=
  let t := s.state
  s!"{label} | glycogen {fmt t.glycogen} | insulin {fmt t.insulin} | carb/fat ox {fmt (s.carbOx/duration)}/{fmt (s.fatOx/duration)} | VLDL export {fmt (s.exported/duration)} | DNL {fmt (s.dnl/duration)} | liver Δ {fmt (Feeding.liverChange t.lipid)}%"

def summary (s : State) : IO Unit := do
  let k := Feeding.tissueK s.lipid
  IO.println s!"Δ lipid stores (kcal) — adipose {fmt (s.lipid.adipose-reference.lipid.adipose)}, liver {fmt (s.lipid.liver-reference.lipid.liver)}, muscle {fmt (s.lipid.muscle-reference.lipid.muscle)}, VLDL {fmt (s.vldl-reference.vldl)}"
  IO.println s!"K50 liver/peripheral {fmt k.hepatic}/{fmt k.peripheral} µU/mL. Clamp at 40 µU/mL — {describe (Dynamics.clamp s)} mg/kg/min."

def comparison : IO UInt32 := do
  IO.println header
  IO.println "14 days per scenario, 2000 kcal/day demand. The 600 kcal substitution replaces half carbohydrate and half fat."
  for (label, u) in [("Reference", maintenance),
      ("Glucose substitution", ⟨325,175/2,175/2,500⟩),
      ("Glucose added", ⟨400,125,125,500⟩),
      ("Saturated fat added", ⟨250,275,125,500⟩),
      ("Unsaturated fat added", ⟨250,125,275,500⟩)] do
    let some r := Dynamics.run standard reference (days 14 u) | do
      IO.eprintln s!"The dynamic model could not simulate the 14-day scenario for {label}."
      return 1
    IO.println (line label r 14)
  IO.println "These equations have no clinical calibration. See docs/DYNAMICS.md."
  return 0

def csvHeader := "day,phase,adipose_kcal,liver_kcal,muscle_kcal,vldl_kcal,glycogen_kcal,glucose_kcal,insulin_pmol_L,carb_ox_kcal,fat_ox_kcal,lipolysis_kcal,export_kcal,clearance_kcal,glycogen_release_kcal,dnl_kcal,energy_change_kcal"

def csvRow (index : Nat) (phase : String) (s : Summary) : String :=
  let t := s.state
  let vals := [t.lipid.adipose, t.lipid.liver, t.lipid.muscle, t.vldl, t.glycogen, t.glucose,
    t.insulin, s.carbOx, s.fatOx, s.mobilized, s.exported, s.cleared, s.glycogenRelease, s.dnl,
    t.total - reference.total]
  s!"{index},{phase}," ++ String.intercalate "," (vals.map fmt)

def trace (csv : Bool) (p : Settings) (u : Input) (n recovery : Nat) : IO UInt32 := do
  unless 0 < n ∧ u.valid do
    IO.eprintln "Require positive feeding days and nonnegative intake and expenditure."
    return 1
  if csv then
    IO.println csvHeader
    IO.println (csvRow 0 "initial" {state := reference})
  else
    IO.println header
    IO.println s!"Feeding net {fmt (4*u.net)} kcal/day for {n} days. Reference diet for {recovery} days."
  let mut s := reference
  for index in [:n+recovery] do
    let feeding := index < n
    let phase := if feeding then "feeding" else "recovery"
    let diet := if feeding then u else maintenance
    let some result := Dynamics.run p s (days 1 diet) | do
      IO.eprintln s!"Infeasible step on day {index+1}. Check available stores and settings."
      return 1
    s := result.state
    if csv then IO.println (csvRow (index+1) phase result)
    else IO.println (line s!"Day {index+1} {phase}" result 1)
  unless csv do
    IO.println s!"Energy change {fmt (s.total-reference.total)} kcal. Balance residual {s.total-reference.total-4*n*u.net} kcal."
    summary s
  return 0

def invalid : IO UInt32 := do
  IO.eprintln usage
  return 2

def main (args : List String) : IO UInt32 := do
  match args with
  | [] => comparison
  | ["--help"] => IO.println usage; return 0
  | kind :: duration :: c :: a :: b :: q :: rest =>
    unless kind == "trace" || kind == "csv" do return ← invalid
    let some n := duration.toNat? | invalid
    let some [carb,sat,unsat,demand] := [c,a,b,q].mapM parseRat | invalid
    let some (recovery,p) := (do
      match rest with
      | [] => return (0,standard)
      | [arg] =>
        if let some k := arg.toNat? then return (k,standard)
        return (0, ← settings arg)
      | [duration,mode] => return (← duration.toNat?, ← settings mode)
      | _ => none : Option (Nat × Settings)) | invalid
    trace (kind == "csv") p (fromDaily carb sat unsat demand) n recovery
  | _ => invalid
end Dynamic

end CLI.IR
