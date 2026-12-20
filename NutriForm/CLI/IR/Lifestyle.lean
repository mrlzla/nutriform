module
public import NutriForm.CLI.IR.Core
public import NutriForm.Insulin.Context
public import NutriForm.Insulin.Drinks

public section
open NutriForm
namespace CLI.IR
open NutriForm.Insulin

namespace Lifestyle
open NutriForm.Insulin.Context

def usage := "nutriform ir routine DAYS KG MINUTES SLEEP_HOURS [FUEL_SHARE]\n" ++
  "The session replaces sitting. Use 4–8.5 hours of sleep opportunity. FUEL_SHARE defaults to 0.5.\n" ++
  "nutriform ir breaks\nnutriform ir drinks [DAILY_CARB_G replace|add FRUCTOSE_ROUTE]"

def invalid : IO UInt32 := do
  IO.eprintln usage
  return 2

def routine (n : Nat) (kg minutes sleep share : Rat) : IO UInt32 := do
  let x : Session := ⟨.sitting, minutes, kg, sleep, share⟩
  unless x.valid ∧ 0 < n do
    IO.eprintln "Require positive days and kg, 0–360 minutes, 4–8.5 hours in bed and share 0–1."
    return 1
  IO.println "Illustrative routine. Reference food 2000 kcal/day. Activity replaces quiet sitting."
  IO.println s!"{n} days, {number kg} kg, {number minutes} min/day, {number sleep} h in bed, activity carbohydrate target {number share}."
  IO.println "Activity | added kcal/day | total energy change (kcal) | glycogen (kcal) | liver change (%) | insulin signal (pmol/L)"
  for (label,a) in [("sitting",Activity.sitting),("slow walk",.walk),("brisk walk",.brisk),
                     ("resistance",.resistance),("cycling",.cycle)] do
    let sess := {x with activity := a}
    let some s := Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance sess n | do
      IO.eprintln "A scenario exhausted the tracked stores. No clipping or imputation."
      return 1
    IO.println s!"{label} | {fmt sess.cost} | {fmt (s.total-Dynamics.reference.total)} | {fmt s.glycogen} | {fmt (Feeding.liverChange s.lipid)} | {fmt s.insulin}"
  IO.println "Sleep mapping is an exploratory interpolation from one night (PMID 20371664). Repeated exposure is unvalidated."
  IO.println "With 8.5 hours, sleep multipliers are neutral. This insulin signal is not a measured sensitivity index."
  IO.println s!"Sleep transfer test: 4 vs 8 h clamp production ratio {fmt Sleep.predicted} predicted, {fmt Sleep.observed} observed (Rao, PMID 25658017). Opposite direction."
  return 0

def breaks : IO Unit := do
  let pred := Breaks.predict Breaks.testSit
  IO.println "Training: Dunstan 2012 (PMID 22374636), 2 min light walking every 20 min."
  IO.println "Test: Dempsey 2016 (PMID 27208318), 3 min every 30 min in adults with type 2 diabetes."
  IO.println "Relative reduction in post-meal incremental area vs sitting. Test sitting levels used only for normalization."
  for (label,fit,sit,obs,other,y) in [
      ("Glucose",Breaks.fit.glucose,Breaks.testSit.glucose,Breaks.testLight.glucose,
        Breaks.testResistance.glucose,pred.glucose),
      ("Insulin",Breaks.fit.insulin,Breaks.testSit.insulin,Breaks.testLight.insulin,
        Breaks.testResistance.insulin,pred.insulin)] do
    let estimated := 100*(1-fit)
    let actual := 100*(1-obs/sit)
    IO.println s!"{label} | predicted {fmt estimated}% | walking observed {fmt actual}% | error {fmt (estimated-actual)} pp"
    IO.println s!"  Test iAUC predicted {fmt y}, observed {fmt obs}. Resistance breaks observed reduction {fmt (100*(1-other/sit))}%."
  IO.println "Glucose in mmol·h/L and insulin in pmol·h/L. Different windows and populations. Only walking was fitted."

def drinkName : Drinks.Drink → String
  | .glucose => "glucose"
  | .fructose => "fructose"
  | .hfcs55 => "HFCS-55"
  | .sucrose => "sucrose"
  | .orange => "100% OJ"

def drinks (g : Rat) (m : Drinks.Mode) (r : Rat) : IO UInt32 := do
  unless 0 < g ∧ 0 ≤ r ∧ r ≤ 1 ∧ (m = .add ∨ g ≤ 250) do
    IO.eprintln "Require positive daily carbs (≤250 g for replacement) and routing fraction 0–1."
    return 1
  IO.println s!"14-day synthetic comparison, {number g} g/day beverage carbohydrate, {number (4*(Drinks.dailyStep m g).net)} kcal/day net."
  IO.println s!"Assumed direct hepatic lipid route for fructose: {fmt (100*r)}%. Zero is the equal-carbohydrate model."
  IO.println "Beverage | glucose / fructose / other (g-equivalent) | liver lipid change (%) | insulin signal (pmol/L)"
  for d in Drinks.all do
    let some s := Drinks.simulate Dynamics.standard m d g r 14 | do
      IO.eprintln "Infeasible beverage scenario."
      return 1
    IO.println s!"{drinkName d} | {fmt (g*d.glucoseShare)} / {fmt (g*d.fructoseShare)} / {fmt (g*d.otherShare)} | {fmt (Feeding.liverChange s.lipid)} | {fmt s.insulin}"
  IO.println "These outputs do not measure insulin resistance. The route is hypothetical. No juice-specific protective effect is encoded."
  IO.println "Evidence: fructose and HFCS lowered Matsuda ISI vs aspartame in one study (PMID 38201980)."
  IO.println s!"OJ vs sucrose pilot (PMID 33652807): Matsuda changes {fmt Drinks.Pilot.orangeMatsuda} vs {fmt Drinks.Pilot.sucroseMatsuda}, between-group p={fmt Drinks.Pilot.betweenP}."
  IO.println "No direct OJ vs HFCS verdict. See docs/VALIDATION.md for the conflicting juice evidence."
  IO.println "Separate randomized tracer study (PMID 33684506). Hepatic fatty acid synthesis marker, not insulin sensitivity."
  IO.println s!"Zero direct test-drink glucose: control {fmt Drinks.Tracer.control} vs fructose {fmt Drinks.Tracer.fructose}%/day. A shared prediction needs ≥{fmt Drinks.Tracer.tolerance} pp/day discrepancy per arm."
  IO.println s!"Sucrose arm: glucose-only estimate {fmt (Drinks.Tracer.glucoseOnly 40)}, additive estimate {fmt (Drinks.Tracer.additive 40 40)}, reported {fmt Drinks.Tracer.sucrose}%/day."
  return 0

end Lifestyle

end CLI.IR
