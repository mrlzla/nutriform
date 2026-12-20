module
public import NutriForm.Numbers
public import NutriForm.Insulin.Experiments

public section
open NutriForm
namespace CLI.IR
open NutriForm.Insulin

def name : Driver → String
  | .none => "control"
  | .overflow => "overflow"
  | .total => "total"

def describe (f : Flux) : String :=
  let gir := if f.required < 0 then s!"{fmt f.required} (would require removal)"
    else fmt f.required
  s!"HGP {fmt f.production}  |  disposal {fmt f.disposal}  |  required infusion {gir}"

def explain := "Synthetic fixed-glucose probe. K50 in µU/mL, fluxes in mg/kg/min, rounded to 0.01."

def scenario (m : Model) (d : Day) (days : Nat) (i : Rat) : IO UInt32 := do
  let some rows := compare m d days i | do
    IO.eprintln "Invalid scenario. Require nonnegative inputs and sufficient tracked stores for a deficit."
    return 1
  let some (_, first) := rows.head? | do
    IO.eprintln "No tissue response observations were supplied for the clamp comparison."
    return 1
  IO.println explain
  IO.println s!"{days} days at {number d.net} kcal/day net. Capacity {number m.storage.capacity} kcal, daily limit {fmt m.storage.dailyLimit} kcal/day."
  IO.println s!"Stored increments (kcal) — adipose {fmt first.stores.adipose}, other {fmt first.stores.other}, total {fmt first.stores.total}."
  IO.println s!"Clamp insulin {number i} µU/mL. Fractional K50 gains per 1000 kcal — liver {number m.gain.liverGain}, peripheral {number m.gain.peripheralGain}."
  for (driver, p) in rows do
    IO.println s!"{name driver}  |  K50 liver {fmt p.k.hepatic}, peripheral {fmt p.k.peripheral}  |  {describe p.flux}"
  IO.println "Control ignores storage. Overflow uses the other pool. Total uses both pools. The other pool is a proxy. No patient prediction."
  return 0

def paired : IO Unit := do
  IO.println "Matched synthetic clamps at 40 µU/mL (mg/kg/min). Max production 2, basal disposal 1 and stimulated reserve 5."
  IO.println s!"Higher liver K50       |  {describe Paired.hepaticCase}"
  IO.println s!"Higher peripheral K50  |  {describe Paired.peripheralCase}"
  IO.println "Infusion alone cannot distinguish these mechanisms. A production measurement separates them."

def study : IO Unit := do
  IO.println "Brøns et al. (2009), 26 young men, five days of high-fat overfeeding vs control."
  IO.println s!"Fasting insulin means {number Brons.fastingControl} → {number Brons.fastingOverfed} pmol/L. Reported fasting HGP rose {Brons.reportedHGPRise}%."
  IO.println s!"At fixed maximal production, treating group means as one response requires the hepatic K50 ratio to exceed {Brons.requiredShift} (about {fmt Brons.requiredShift})."
  IO.println s!"Stimulated disposal {number Brons.clampRdControl} → {number Brons.clampRdOverfed} mg/kg fat-free mass/min (p = 0.41)."
  IO.println "The ratio is conditional, not a fitted effect. The diet changed both energy and fat. See docs/INSULIN.md."

end CLI.IR
