import NutriForm.Paths
import NutriForm.CLI.Mediation
import NutriForm.CLI.Causal
import NutriForm.CLI.Physiology
import NutriForm.CLI.Personal
import NutriForm.Validation.MealHistory
import NutriForm.Validation.SensorPanel
import NutriForm.Validation.EatingBehavior
import NutriForm.Validation.IncidentDiabetes
import NutriForm.CLI.Food
import NutriForm.CLI.Claims
import NutriForm.CLI.Diet
import NutriForm.CLI.Interactions
import NutriForm.CLI.Mechanisms
import NutriForm.CLI.Meals
import NutriForm.CLI.Regulation
import NutriForm.CLI.Longitudinal
import NutriForm.CLI.Pathways
import NutriForm.Numbers
import NutriForm.Validation.Beverage
import NutriForm.Insulin.Context
import NutriForm.Insulin.Drinks
import NutriForm.Validation.Holdout
import NutriForm.Insulin.Dynamics
import NutriForm.Insulin.Experiments
import NutriForm.Insulin.Calibration
import NutriForm.Protocols
import NutriForm.Questions
import NutriForm.Macros
import NutriForm.Scenarios

open NutriForm

namespace CLI

def usage := "nutriform demo\n" ++
  "nutriform food --help                               (composition and processing)\n" ++
  CLI.Personal.help ++ "\n" ++
  "nutriform meal-history [offsets] | sensor-panel | eating-behavior | incident-diabetes\n" ++
  "nutriform diet --help                               (validation and menu optimization)\n" ++
  "nutriform ir [mediation|causal|physiology|validate|fructose|matrix|process|course|adapt|--help]                (insulin resistance)\n" ++
  "nutriform reconcile BALANCE_ERROR DXA_ERROR            (total g)\n" ++
  "nutriform necessity [LOSS_ERROR CARB_CHANGE_ERROR]    (g/day)\n" ++
  "nutriform uv MINUTES INDEX                             (constant UV index)\n" ++
  "nutriform keto LDL_WEIGHT TG_WEIGHT [LDL_ERROR TG_ERROR]\n" ++
  Claims.help ++ "\n" ++
  "nutriform claims [1-7] | macros\n" ++
  "nutriform check ID point|ci|randomized THRESHOLD       (≥)\n" ++
  "nutriform check ID bound THRESHOLD ABSOLUTE_ERROR      (≥)\n" ++
  "nutriform glucose DOSE STOMACH CAP|unknown THRESHOLD   (g)\n" ++
  "nutriform hall ERROR                                  (g/day)\n" ++
  "Use integers, decimals or fractions with a positive denominator."

def label : Verdict → String
  | .inconsistent => "inconsistent"
  | .entailed => "entailed"
  | .refuted => "refuted"
  | .undetermined => "undetermined"

open Evidence

namespace IR
open NutriForm.Insulin

def help := Mediation.help ++ "\n" ++ Causal.help ++ "\n" ++ Physiology.help ++ "\n" ++ Pathways.help ++ "\nnutriform ir [demo|paired|study]\n" ++
  "nutriform ir routine DAYS KG MINUTES SLEEP_HOURS [FUEL_SHARE]\n" ++
  "nutriform ir breaks\n" ++
  "nutriform ir drinks [DAILY_CARB_G replace|add FRUCTOSE_ROUTE]\n" ++
  InteractionReport.usage ++ "\n" ++ Mechanisms.usage ++ "\n" ++ MealReport.usage ++ "\n" ++
  RegulationReport.usage ++ "\n" ++
  LongReport.usage ++ "\n" ++
  "nutriform ir validate folds|grid|predict|juice|csv\n" ++
  "nutriform ir validate [COMPENSATION_FRACTION]         (study holdout)\n" ++
  "nutriform ir dynamic [--help|trace|csv]               (six-hour steps)\n" ++
  "nutriform ir feed [DAYS PACKET_KCAL NET_SURPLUS]     (kcal/day)\n" ++
  "nutriform ir mix DAYS NET_SURPLUS GLUCOSE_G SFA_G UFA_G [MIXED_SUGARS_G]\n" ++
  "nutriform ir fit [ERROR]                             (percentage points)\n" ++
  "nutriform ir transfer GLUCOSE_KCAL                    (kcal/day)\n" ++
  "nutriform ir study [HGP_RISE_ERROR INSULIN_ERROR]    (percentage points, pmol/L per arm)\n" ++
  "nutriform ir run DAYS INTAKE EXPENDITURE CAP DAILY_LIMIT INSULIN [LIVER_GAIN PERIPHERAL_GAIN]\n" ++
  "nutriform ir buffer DAYS INTAKE EXPENDITURE CAP CEILING ADIPOSE_K STORAGE_INSULIN CLAMP_INSULIN\n" ++
  "nutriform ir clamp HEPATIC_K PERIPHERAL_K INSULIN\n" ++
  "Energy in kcal, daily flows in kcal/day, insulin and K in µU/mL. Synthetic scenarios."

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
  let some (_, first) := rows.head? | return 1
  IO.println explain
  IO.println s!"{days} days at {number d.net} kcal/day net. Capacity {number m.storage.capacity} kcal, daily limit {fmt m.storage.dailyLimit} kcal/day."
  IO.println s!"Stored increments (kcal) — adipose {fmt first.stores.adipose}, other {fmt first.stores.other}, total {fmt first.stores.total}."
  IO.println s!"Clamp insulin {number i} µU/mL. Fractional K50 gains per 1000 kcal — liver {number m.gain.liverGain}, peripheral {number m.gain.peripheralGain}."
  for (driver, p) in rows do
    IO.println s!"{name driver}  |  K50 liver {fmt p.k.hepatic}, peripheral {fmt p.k.peripheral}  |  {describe p.flux}"
  IO.println "Control ignores storage. Overflow uses the other pool. Total uses both pools. The other pool is a proxy. No patient prediction."
  return 0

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

namespace Benchmark
open NutriForm.Validation

def stats (label : String) (rows : List Prediction) (f : Prediction → Rat) : IO Unit := do
  let l := losses f rows
  IO.println s!"{label} | n={l.count} | MAE {fmt (l.absolute/l.count)} | mean signed error {fmt (l.signed/l.count)} | MSE {fmt (l.squared/l.count)}"

def table (label : String) (rows : List Prediction) : IO Unit := do
  IO.println s!"\n{label} · liver fat change in percentage points"
  IO.println "Study / arm | observed | fitted | fitted minus observed | original"
  for x in rows do
    let p := x.row.protocol
    let name := match p.trial with
      | .luukkonen => "Luukkonen"
      | .lipogain => "LIPOGAIN"
      | .lipogain2 => "LIPOGAIN-2"
    IO.println s!"{name} / {p.arm} | {fmt x.row.changePP} | {fmt x.fitted} | {fmt (x.fitted-x.row.changePP)} | {fmt x.original}"
  stats "Fitted" rows Prediction.fitted
  stats "Original" rows Prediction.original
  stats "No change" rows (fun _ => 0)

def juiceTest : IO UInt32 := do
  let some l := Beverage.fitLine Beverage.train | return 1
  IO.println "Matsuda insulin sensitivity index change, higher is more sensitive. Rounded arm means."
  IO.println s!"HFCS-55 training line (PMID 35458210): {l.intercept} + ({l.slope}) × dose in % energy requirement."
  IO.println "All four ingredient models give identical training predictions. Test only: OJ vs sucrose (PMID 33652807)."
  IO.println s!"Observed OJ {fmt Drinks.Pilot.orangeMatsuda}, sucrose {fmt Drinks.Pilot.sucroseMatsuda}, difference {fmt Drinks.Pilot.contrast}, p = {fmt Drinks.Pilot.betweenP}."
  IO.println "Hypothesis | OJ | sucrose | OJ minus sucrose | test MAE"
  for h in Beverage.hypotheses do
    let label := match h with
      | .total => "total carbohydrate"
      | .fructose => "fructose"
      | .glucose => "glucose"
      | .glucoseWithOligos => "glucose + oligosaccharides"
    let o := Beverage.orange l h
    let s := Beverage.sugar l h
    IO.println s!"{label} | {fmt o} | {fmt s} | {fmt (o-s)} | {fmt (Beverage.mae l h)}"
  IO.println "This is an exploratory cross-study comparison. It cannot establish that juice improves insulin sensitivity."
  return 0

def folds : IO UInt32 := do
  let some reports := crossValidate 0 | return 1
  IO.println "Secondary study-wise cross-validation. Fit on two studies, evaluate the remaining one."
  for f in reports do
    let p := f.chosen.params
    IO.println s!"Training n={f.chosen.loss.count} arms. SFA={fmt p.satDelivery}, UFA={fmt p.unsatDelivery}, clearance={fmt p.clearance}"
    table "Excluded study" f.predictions
  let pooled := reports.flatMap Fold.predictions
  IO.println "\nAll out-of-fold predictions, weighted equally by arm"
  stats "Fitted" pooled Prediction.fitted
  stats "Original" pooled Prediction.original
  stats "No change" pooled (fun _ => 0)
  return 0

def predictions : IO UInt32 := do
  let some c := fit 0 | return 1
  let some ys := forecasts c 0 | return 1
  IO.println "Training-only fit, exact predicted changes in pp (no evaluation outcomes read)"
  for row in evaluation, y in ys do
    IO.println s!"{repr row.trial} {row.arm} | {y}"
  return 0

def profile : IO UInt32 := do
  let some fits := fitGrid 0 | return 1
  IO.println "sat_delivery,unsat_delivery,vldl_clearance,train_mae,train_mse"
  for c in fits do
    let p := c.params
    let l := c.loss
    IO.println s!"{p.satDelivery},{p.unsatDelivery},{p.clearance},{l.absolute/l.count},{l.squared/l.count}"
  return 0

def csv : IO UInt32 := do
  let some r := validate 0 | return 1
  let some secondary := crossValidate 0 | return 1
  IO.println "split,study,arm,observed_pp,predicted_pp,error_pp,original_pp"
  for (label,rows) in [("train", r.train), ("test", r.test),
      ("crossval", secondary.flatMap Fold.predictions)] do
    for v in rows do
      let p := v.row.protocol
      let name := match p.trial with
        | .luukkonen => "Luukkonen"
        | .lipogain => "LIPOGAIN"
        | .lipogain2 => "LIPOGAIN-2"
      IO.println s!"{label},{name},{p.arm},{v.row.changePP},{v.fitted},{v.fitted-v.row.changePP},{v.original}"
  return 0

def main (c : Rat) : IO UInt32 := do
  if c < 0 || 1 < c then
    IO.eprintln "Compensation must lie between 0 and 1."
    return 1
  let some r := validate c | do
    IO.eprintln "One or more simulations failed. No studies were dropped."
    return 1
  let p := r.chosen.params
  IO.println "Retrospective study holdout. Fit on Luukkonen only. Outcomes are group summaries."
  IO.println s!"Extra nonprotein energy offset by expenditure: {fmt (100*c)}%. Uniform 2000 kcal/day background."
  IO.println s!"Grid {r.fits.length} | squared-error ties {(ties r).length} | selected SFA {fmt p.satDelivery}, UFA {fmt p.unsatDelivery}, VLDL clearance {fmt p.clearance}"
  for x in ties r do
    IO.println s!"  tied delivery/clearance {fmt x.params.satDelivery}, {fmt x.params.unsatDelivery}, {fmt x.params.clearance} | identical arm predictions: {equivalent r x c}"
    let some sat := training.head? | return 1
    let some t := Dynamics.run x.params Dynamics.reference
        (Dynamics.days sat.protocol.duration (sat.protocol.input c)) | return 1
    IO.println s!"    Distinguishing readout, final SAT-arm circulating VLDL lipid (model kcal): {fmt t.state.vldl}"
  let close := near r (1/10)
  IO.println s!"Fits with training MAE ≤ selected MAE + 0.10 pp: {close.length}"
  table "Training" r.train
  table "Held out" r.test
  IO.println "MAE and bias in percentage points, MSE in squared points. Arms within studies are related."
  IO.println "MRI/MRS and baseline scaling are approximations. This does not validate insulin sensitivity or personal predictions."
  return 0
end Benchmark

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
    let some r := Dynamics.run standard reference (days 14 u) | return 1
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
  let some (_, first) := packets.head? | return 1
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
    let some r := fit | return 1
    let some y := Luukkonen.replay r | return 1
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
    let some y := Johnston.projection share kcal | return 1
    let dir := if 0 < y then "rise" else if y = 0 then "unchanged" else "fall"
    let some r := Luukkonen.fitted share | return 1
    let some zeroNet := Luukkonen.predict r (Arm.glucose.packet kcal) 0 Johnston.days | do
      IO.eprintln "The maintenance projection exhausted a tissue pool."
      return 1
    let some cutoff := glucoseCutoff r | return 1
    IO.println s!"  {title} | maintenance {fmt zeroNet}% | overfeeding {fmt y}% ({dir})"
    IO.println s!"    Modeled liver lipid increases above {fmt cutoff} kcal/day if the whole packet is retained."
  IO.println "These are model properties, not clinical thresholds or intake targets. No causal effect on insulin resistance follows."
  return 0

end Diet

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

def invalid : IO UInt32 := do
  IO.eprintln help
  return 2

def main (args : List String) : IO UInt32 := do
  match args with
  | [] | ["demo"] =>
    let rc ← scenario illustration ⟨2500, 2000⟩ 6 40
    IO.println ""
    paired
    IO.println ""
    study
    return rc
  | "mediation" :: rest => Mediation.run rest
  | "causal" :: rest => Causal.run rest
  | "physiology" :: rest => Physiology.run rest
  | "validate" :: "interactions" :: tail => InteractionReport.main tail
  | "validate" :: "mechanisms" :: tail => Mechanisms.report tail
  | "validate" :: "meals" :: tail => MealReport.report tail
  | "validate" :: "regulation" :: tail => RegulationReport.report tail
  | "validate" :: "longitudinal" :: tail => LongReport.main tail
  | "curve" :: tail => RegulationReport.curve tail
  | "regulate" :: tail => RegulationReport.main tail
  | "meals" :: tail => MealReport.main tail
  | "kinetics" :: tail => Mechanisms.runCourse tail
  | "validate" :: "sugars" :: _ | "fructose" :: _ | "matrix" :: _ | "process" :: _
  | "course" :: _ | "adapt" :: _ => Pathways.main args
  | ["breaks"] => Lifestyle.breaks; return 0
  | ["routine"] => Lifestyle.routine 1 70 30 (17/2) (1/2)
  | "routine" :: duration :: args =>
    let some n := duration.toNat? | Lifestyle.invalid
    let some parsed := args.mapM parseRat | Lifestyle.invalid
    match parsed with
    | [kg, minutes, sleep] => Lifestyle.routine n kg minutes sleep (1/2)
    | [kg, minutes, sleep, share] => Lifestyle.routine n kg minutes sleep share
    | _ => Lifestyle.invalid
  | ["drinks"] => Lifestyle.drinks 50 .replace 0
  | ["drinks", grams, mode, route] =>
    let some g := parseRat grams | Lifestyle.invalid
    let some r := parseRat route | Lifestyle.invalid
    match mode with
    | "add" => Lifestyle.drinks g .add r
    | "replace" => Lifestyle.drinks g .replace r
    | _ => Lifestyle.invalid
  | ["validate"] => Benchmark.main 0
  | ["validate", "csv"] => Benchmark.csv
  | ["validate", "juice"] => Benchmark.juiceTest
  | ["validate", "folds"] => Benchmark.folds
  | ["validate", "predict"] => Benchmark.predictions
  | ["validate", "grid"] => Benchmark.profile
  | ["validate", value] =>
    let some c := parseRat value | invalid
    Benchmark.main c
  | "dynamic" :: rest => Dynamic.main rest
  | ["feed"] => Diet.runBlock 14 600 (Diet.armsAt 600)
  | ["feed", duration, kcal, surplus] =>
    let some days := duration.toNat? | invalid
    let some [k,e] := [kcal,surplus].mapM parseRat | invalid
    Diet.runBlock days e (Diet.armsAt k)
  | "mix" :: duration :: inputs =>
    let some days := duration.toNat? | invalid
    let some inputs := inputs.mapM parseRat | invalid
    let e :: g :: s :: u :: tail := inputs | invalid
    let sugars ← match tail with
      | [] => pure (0 : Rat)
      | [a] => pure a
      | _ => return ← invalid
    Diet.runBlock days e [("custom mixture", ⟨g,s,u,sugars⟩)]
  | ["fit"] => Diet.fitReport 0
  | ["fit", error] =>
    let some e := parseRat error | invalid
    Diet.fitReport e
  | ["transfer", kcal] =>
    let some k := parseRat kcal | invalid
    Diet.transfer k
  | ["paired"] => paired; return 0
  | ["study"] => study; return 0
  | ["study", rise, arm] =>
    let some r := parseRat rise | invalid
    let some a := parseRat arm | invalid
    if r < 0 || a < 0 then
      IO.eprintln "Both assumed error bounds must be nonnegative."
      return 1
    study
    IO.println s!"Assumed errors ≤ {number r} percentage points on HGP rise and ≤ {number a} pmol/L per insulin mean."
    if Brons.robust r a then
      IO.println "A fixed hepatic response conflicts with both trends under these assumptions."
    else
      IO.println "These bounds no longer guarantee the two trends together."
    return 0
  | ["--help"] => IO.println help; return 0
  | ["clamp", liver, peripheral, insulin] =>
    let some [h, p, i] := [liver, peripheral, insulin].mapM parseRat | invalid
    let m := { illustration with referenceK := ⟨h, p⟩ }
    let some result := probe m .none empty i | do
      IO.eprintln "Both K50 values must be positive and insulin nonnegative."
      return 1
    IO.println explain
    IO.println (describe result.flux)
    return 0
  | "run" :: n :: inputs =>
    let some days := n.toNat? | invalid
    let some inputs := inputs.mapM parseRat | invalid
    let intake :: expenditure :: cap :: limit :: i :: gains := inputs | invalid
    let gain ← match gains with
      | [] => pure illustration.gain
      | [a, b] => pure (Coupling.mk a b)
      | _ => return ← invalid
    scenario {illustration with storage := ⟨cap, limit⟩, gain} ⟨intake, expenditure⟩ days i
  | "buffer" :: n :: inputs =>
    let some days := n.toNat? | invalid
    let some [intake, expenditure, cap, ceiling, k, exposure, i] := inputs.mapM parseRat | invalid
    let m := {illustration with storage := ⟨cap, 0⟩}
    let some m := withBuffer m ⟨ceiling, k, exposure⟩ | do
      IO.eprintln "Require positive adipose K50 and nonnegative storage insulin and ceiling."
      return 1
    scenario m ⟨intake, expenditure⟩ days i
  | _ => invalid
end IR

def intervalText (i : Interval) := s!"[{number i.lower}, {number i.upper}]"

def designText : Design → String
  | .trial => "randomized trial"
  | .trialReview => "review of randomized trials"
  | .crossover => "randomized crossover"
  | .cohort => "cohort association"

def recordText (r : Record) : String :=
  let scale := r.scope.scale
  let point := match r.estimate with
    | .subtract a b => s!"{number a} vs {number b}, difference {number r.estimate.value}"
    | .published x => number x
  let ci := match r.ci95 with
    | none => "no contrast CI entered"
    | some i =>
      let dir := match position i scale.nullValue with
        | .below => "below"
        | .above => "above"
        | .overlaps => "includes"
      s!"95% CI {intervalText i} ({dir} {scale.nullValue})"
  s!"[{r.id}] {r.scope.describe}\n  {point} {scale.unit}, {ci}. {r.note}\n" ++
    s!"  {designText r.source.design} · {r.source.url} · {r.source.locator}"

def review (t : Topic) : String :=
  let rows := String.intercalate "\n" ((forTopic t).map recordText)
  let gap := if t.matches.isEmpty then "No exact match in this library" else "Matching report available"
  s!"{t.title}\n{rows}\nScope note — {t.limit}\n{gap} for {t.openComparison.describe}."

def listTopics : IO Unit := do
  IO.println "Draft evidence index. Use claims N for original records or claims evaluate N for the integrated assessment."
  for t in topics do
    let ids := String.intercalate ", " ((forTopic t).map Record.id)
    IO.println s!"{t.title}\n  {ids}"

def query (id : String) (target : Target) (t : Rat) : IO UInt32 := do
  let some r := records.find? (fun row => row.id == id) | do
    IO.eprintln "Unknown record. Use claims to list IDs."
    return 2
  let q : Claim := ⟨r.scope, target, t⟩
  IO.println "Draft transcription. First arm relative to the second."
  IO.println (recordText r)
  match assess r q with
  | .error gap =>
    IO.eprintln <| match gap with
      | .invalidRecord => "Invalid source record."
      | .scopeMismatch => "The requested comparison differs from the study."
      | .noInterval => "No 95% confidence interval for this contrast was entered."
      | .observational => "This cohort cannot answer a randomized-comparison query."
      | .negativeError => "The discrepancy bound must be nonnegative."
    return 1
  | .ok v =>
    let kind := match target with
      | .displayed => "Displayed estimate"
      | .confidenceRange => "Value within the reported CI (interval geometry only)"
      | .randomizedReport => "Displayed randomized comparison"
      | .sensitivity e => s!"Value (assuming absolute error ≤ {number e} {r.scope.scale.unit})"
    IO.println s!"{kind} ≥ {number t} {r.scope.scale.unit} — {label v}"
    if let .ok i := assessRange r q then
      IO.println s!"Checked range {intervalText i}. No inference outside the stated comparison."
    return 0

def necessity (e c : Rat) : IO UInt32 := do
  if e < 0 || c < 0 then
    IO.eprintln "Both absolute error bounds must be nonnegative."
    return 1
  IO.println Hall.report
  IO.println s!"Assumed errors ≤ {number e} g/day on mean loss and ≤ {number c} g/day on carbohydrate change."
  if Hall.robust e c then
    IO.println "The counterexample holds throughout these bounds, given the prescribed energy cut."
  else
    IO.println "Undetermined under these bounds. This does not establish necessity."
  return 0

def uv (minutes index : Rat) : IO UInt32 := do
  if minutes < 0 || index < 0 then
    IO.eprintln "Minutes and UV Index must be nonnegative."
    return 1
  IO.println s!"Reference surface at constant UV Index {number index} for {number minutes} min."
  IO.println s!"Erythemally weighted exposure {number (UV.constantDose minutes index)} J/m²."
  IO.println "This is ambient exposure. It does not determine safe time or personal dose."
  return 0

def keto (ldl tg ldlError tgError : Rat) : IO UInt32 := do
  unless ldlError ≥ 0 ∧ tgError ≥ 0 do
    IO.eprintln "Both error bounds must be nonnegative."
    return 1
  if h : 0 < ldl ∧ 0 < tg then
    let w : OutcomeTradeoff.Weights := ⟨ldl, tg, h.1, h.2⟩
    let i := w.range ldlError tgError
    IO.println "Keto-Med, 12 weeks. Lower is preferred for both LDL and triglyceride changes."
    IO.println s!"Weighted keto minus Mediterranean-plus score {number w.displayedScoreContrast}."
    IO.println s!"Score range {intervalText i} for assumed errors of {number ldlError} and {number tgError} percentage points."
    IO.println <| match position i 0 with
      | .below => "Keto has the lower score throughout."
      | .above => "Mediterranean-plus has the lower score throughout."
      | .overlaps => if i.lower == i.upper then "Tie." else "No strict ranking throughout the range."
    IO.println "These weights express preferences over two markers. No overall health ranking follows."
    return 0
  IO.eprintln "Both weights must be positive."
  return 1

def glucose (o : Observation) (t : Rat) : IO UInt32 := do
  IO.println s!"Single dose {o.dose} g, stomach {o.stomach} g, other unabsorbed ≤ {o.cap} g"
  let v := check o t
  IO.println s!"Absorbed ≥ {t} g — {label v}"
  match o.bounds with
  | none =>
    IO.println "No compatible state. Require 0 ≤ stomach ≤ dose and a nonnegative cap."
    return 1
  | some i =>
    IO.println s!"Possible absorption [{i.lower}, {i.upper}] g"
    IO.println s!"At the endpoints, other unabsorbed = {o.upper - i.lower} g and {o.upper - i.upper} g."
    return 0

def hall (e : Rat) : IO UInt32 := do
  if e < 0 then
    IO.eprintln "The discrepancy bound must be nonnegative."
    return 1
  let r := Hall2015.report
  IO.println s!"Draft sensitivity analysis (PMID {r.pmid}), carb minus fat restriction"
  IO.println s!"Reported fat loss contrast {r.contrast} g/day, assumed discrepancy ≤ {e} g/day"
  IO.println s!"Underlying contrast ≥ 0 g/day — {label (Hall2015.checkDirection e)}"
  if let some i := r.bounds e then
    IO.println s!"Possible contrast [{i.lower}, {i.upper}] g/day"
  return 0

def demo : IO UInt32 := do
  IO.println Hall.report
  IO.println ""
  IO.println "Synthetic glucose example with no extra cap, then a 10 g cap"
  let _ ← glucose Glucose.baseline Glucose.target
  IO.println ""
  let _ ← glucose Glucose.measured Glucose.target
  IO.println ""
  hall 36

def invalid : IO UInt32 := do
  IO.eprintln usage
  return 2

end CLI

open CLI in
def dispatch (args : List String) : IO UInt32 := do
  match args with
  | [] | ["demo"] => demo
  | "food" :: rest => CLI.Food.main rest
  | "diet" :: rest => CLI.Diet.main rest
  | "personal" :: opts => CLI.Personal.run opts
  | ["meal-history"] => Validation.MealHistory.run false
  | ["meal-history","offsets"] => Validation.MealHistory.run true
  | ["sensor-panel"] => Validation.SensorPanel.run
  | "eating-behavior" :: rest => Validation.EatingBehavior.run rest
  | ["incident-diabetes"] => do
    let path ← NutriForm.Paths.data "build/incident-diabetes/diabetes.tsv"
    unless ← System.FilePath.pathExists path do
      IO.eprintln "Prepare the public surveys with scripts/prepare_incident_diabetes.py"
      return 2
    Validation.IncidentDiabetes.report path
    return 0
  | ["--help"] | ["-h"] => IO.println usage; return 0
  | "ir" :: rest => IR.main rest
  | ["reconcile", balance, dxa] =>
    let some b := parseRat balance | invalid
    let some d := parseRat dxa | invalid
    if b < 0 || d < 0 then
      IO.eprintln "Both error bounds must be nonnegative."
      return 1
    let i := Hall.commonRange b d
    IO.println "Assuming a shared mean loss in grams for both methods, including all discrepancies."
    if i.upper < i.lower then
      IO.println "Inconsistent under these bounds. The two total error budgets must sum to at least 125 g."
      return 1
    IO.println s!"Compatible mean fat loss {intervalText i} g."
    return 0
  | ["necessity"] => IO.println Hall.report; return 0
  | ["necessity", e, c] =>
    let some le := parseRat e | invalid
    let some ce := parseRat c | invalid
    necessity le ce
  | ["uv", minutes, index] =>
    let some m := parseRat minutes | invalid
    let some u := parseRat index | invalid
    uv m u
  | ["keto", ldl, tg] =>
    let some l := parseRat ldl | invalid
    let some t := parseRat tg | invalid
    keto l t 0 0
  | ["keto", ldl, tg, le, te] =>
    let some l := parseRat ldl | invalid
    let some t := parseRat tg | invalid
    let some a := parseRat le | invalid
    let some b := parseRat te | invalid
    keto l t a b
  | ["macros"] => IO.println Macros.summary; return 0
  | ["claims"] => listTopics; return 0
  | "claims" :: verb :: opts =>
    if ["evaluate","judge","absolute","compare","validate","export","--help"].contains verb then
      if verb == "--help" then
        IO.println Claims.help
        return 0
      return ← Claims.run (verb :: opts)
    let [index] := [verb] ++ opts | invalid
    let some n := index.toNat? | invalid
    if n == 0 then return ← invalid
    let some topic := Evidence.topics[n-1]? | invalid
    IO.println "Draft evidence. CIs describe statistical uncertainty and are not guarantees."
    IO.println (review topic)
    IO.println s!"See claims evaluate {n} for the expanded evaluation and validation."
    return 0
  | ["check", id, mode, threshold] =>
    let some t := parseRat threshold | invalid
    match mode with
    | "point" => query id .displayed t
    | "ci" => query id .confidenceRange t
    | "randomized" => query id .randomizedReport t
    | _ => invalid
  | ["check", id, "bound", threshold, error] =>
    let some t := parseRat threshold | invalid
    let some e := parseRat error | invalid
    query id (.sensitivity e) t
  | ["glucose", dose, stomach, cap, target] =>
    let some d := parseRat dose | invalid
    let some s := parseRat stomach | invalid
    let some t := parseRat target | invalid
    if cap == "unknown" then return ← glucose (emptyingOnly d s) t
    let some c := parseRat cap | invalid
    glucose ⟨d, s, c⟩ t
  | ["hall", error] =>
    let some e := parseRat error | invalid
    hall e
  | _ => invalid

/-- Preserve streaming for large CSVs. Only add a fallback if the command
    returned a failure code without writing to either stream. -/
private def monitor (stream : IO.FS.Stream) (wrote : IO.Ref Bool) : IO.FS.Stream :=
  { stream with
    putStr := fun s => do wrote.set true; stream.putStr s
    write := fun bytes => do wrote.set true; stream.write bytes }

def main (args : List String) : IO UInt32 := do
  try
    let wrote ← IO.mkRef false
    let out := monitor (← IO.getStdout) wrote
    let err := monitor (← IO.getStderr) wrote
    let code ← IO.withStdout out (IO.withStderr err (dispatch args))
    if code != 0 && !(← wrote.get) then
      let command := args.headD "demo"
      if code == 2 then
        IO.eprintln s!"nutriform {command}: invalid arguments or missing input. Check --help and NUTRIFORM_DATA_ROOT."
      else
        IO.eprintln s!"nutriform {command}: evaluation failed. Check assumptions, model files and data coverage."
    return code
  catch err =>
    IO.eprintln s!"nutriform: {err}"
    return 2
