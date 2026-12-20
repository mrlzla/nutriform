module
public import NutriForm.CLI.Mediation
public import NutriForm.CLI.Causal
public import NutriForm.CLI.Physiology
public import NutriForm.CLI.Interactions
public import NutriForm.CLI.Mechanisms
public import NutriForm.CLI.Meals
public import NutriForm.CLI.Regulation
public import NutriForm.CLI.Longitudinal
public import NutriForm.CLI.Pathways
public import NutriForm.CLI.IR.Benchmark
public import NutriForm.CLI.IR.Lifestyle
public import NutriForm.CLI.IR.Dynamic
public import NutriForm.CLI.IR.Diet

public section
open NutriForm
namespace CLI.IR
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

end CLI.IR
