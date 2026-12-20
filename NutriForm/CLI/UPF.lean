module
public import NutriForm.Validation.UPF
public import NutriForm.CLI.Pathways
public import NutriForm.Validation.DiabetesLong

@[expose] public section
namespace CLI.UPF
open NutriForm NutriForm.Validation NutriForm.Food.Processing
open ProcessingMeals (Menu)
open IR.Pathways (precise)

def help := "nutriform diet validate upf [csv|rows]\n" ++
  "nutriform diet upf meal REFERENCE_KCAL REF_KCAL_PER_G NEW_KCAL_PER_G harder|same|softer [PRELOAD_G PRELOAD_KCAL]\n" ++
  "nutriform diet upf dose carrageenan|cmc|ps80|lecithin GRAMS=MG_PER_KG ... (unknown concentration = ?)\n" ++
  "nutriform diet upf fried GRAMS FAT_PCT INITIAL_TPC_PCT BATH_TPC_PCT BATH_FRACTION [ALDEHYDE_UG_PER_G_FOOD]\n" ++
  "nutriform diet upf evidence"

def invalid : IO UInt32 := do IO.eprintln help; return 2

def csv (xs : List String) : String :=
  String.intercalate "," (xs.map fun s => "\"" ++ s.replace "\"" "\"\"" ++ "\"")

def fmt := DiabetesLong.decimal 6

def render (all : List Benchmark.Suite) (args : List String) (original : Bool) : IO UInt32 := do
  unless [[],["csv"],["rows"]].contains args do return ← invalid
  let rows := args == ["rows"]
  let tabular := args == ["csv"]
  if rows then IO.println "module,split,study,arm,unit,observed,baseline,model,low,high"
  else if tabular then IO.println "module,endpoint,unit,reference,rule,train_ids,test_ids,n_groups,rows,baseline_mae,model_mae,wins,limits"
  else
    IO.println "Excluded-study MAE. Compare within rows only. Repeated studies are sensitivity checks."
    IO.println "Experiment | unit | reference | model | groups improved/tested"
  for s in all do
    let some (_,test) := Benchmark.assess s | do
      IO.eprintln s!"Cannot score held-out processing results for {s.name}."
      return 1
    if rows then
      for (split,rs) in [("train",s.train),("test",s.test)] do
        for r in rs do
          IO.println (csv ([s.name,split,r.study,r.arm,s.unit] ++
            [r.observed,r.baseline,r.predicted,r.low,r.high].map fmt))
    else if tabular then
      let ids := fun rs => String.intercalate " / " (Benchmark.studies rs)
      IO.println (csv [s.name,s.endpoint,s.unit,s.baselineName,s.mechanismName,
        ids s.train,ids s.test,toString test.nStudies,toString test.nRows,fmt test.baseline,
        fmt test.model,toString test.wins,s.assumptions])
    else
      IO.println s!"{s.name} | {s.unit} | {precise test.baseline} | {precise test.model} | {test.wins}/{test.nStudies}"
  unless rows || tabular || !original do
    IO.println "Measured pace reuses intake-session data. Urine uses an approximate figure and different assays."
    IO.println "See diet upf evidence for chemical exposures, saturation assumptions and measurement limits."
  return 0

def validate (args : List String) : IO UInt32 := do
  let some all := Validation.UPF.suites | do
    IO.eprintln "Cannot assemble the UPF benchmarks from the intake, texture and frying studies."
    return 1
  render all args true

def meal (k x y state : String) (extra : List String) : IO UInt32 := do
  let texture ← match state with
    | "harder" => pure Texture.harder
    | "same" => pure Texture.unchanged
    | "softer" => pure Texture.softer
    | _ => return ← invalid
  let some [ref,d,e] := [k,x,y].mapM parseRat | return ← invalid
  let some [g,p] := (if extra.isEmpty then ["0","0"] else extra).mapM parseRat | return ← invalid
  let some r := Validation.UPF.forecast ⟨texture,d,e⟩ ref g p | return ← invalid
  IO.println s!"Eating rate relative to reference {precise r.rateRatio}. Density alone {precise r.densityOnly} kcal."
  IO.println s!"With texture {precise r.withTexture} kcal or {precise r.predictedGrams} g before any first course."
  if g > 0 then
    IO.println s!"Total including preload after 15-20 min, mass rule {precise r.massScenario} kcal and energy rule {precise r.energyScenario} kcal."
    IO.println "The combined preload scenario is unvalidated."
  if d < 1.2 || e < 1.2 || d > 1.6 || e > 1.6 then IO.println "Outside the assigned energy-density calibration range."
  IO.println "Group-level scenario assuming the chosen texture contrast. No individual calorie recommendation."
  return 0

def ingredient (agent : Agent) (s : String) : Option Ingredient := do
  let [g,c] := s.splitOn "=" | none
  let grams ← parseRat g
  guard (grams ≥ 0)
  if c == "?" then return ⟨agent,none,grams⟩
  let amount ← parseRat c
  guard (amount ≥ 0 && amount ≤ 1000000)
  return ⟨agent,some amount,grams⟩

def exposures (name : String) (args : List String) : IO UInt32 := do
  let agent ← match name with
    | "carrageenan" => pure Agent.carrageenan
    | "cmc" => pure Agent.celluloseGum
    | "ps80" => pure Agent.polysorbate80
    | "lecithin" => pure Agent.soyLecithin
    | _ => return ← invalid
  if args.isEmpty then return ← invalid
  let some amounts := args.mapM (ingredient agent) | return ← invalid
  let some total := dose agent amounts | do
    IO.println "Dose unknown. At least one consumed item has no measured concentration."
    return 0
  IO.println s!"{name} in the supplied portions {precise total} mg. No absorption or health effect is inferred."
  return 0

def fried (args : List String) : IO UInt32 := do
  let some (g :: fat :: initial :: bath :: share :: extra) := args.mapM parseRat | return ← invalid
  if extra.length > 1 then return ← invalid
  let some k := FryingTransfer.fit FryingTransfer.calibration | do
    IO.eprintln "Cannot fit the transfer of polar compounds from frying oil to food."
    return 1
  let some value := FryingTransfer.transfer k initial bath share | return ← invalid
  let some grams := polarGrams g fat value | return ← invalid
  let some plain := mixedPolarPct initial bath share | return ← invalid
  let some mg := aldehydeMg g (extra.headD 0) | return ← invalid
  IO.println s!"Estimated TPC {precise value}% in edible lipid, {precise grams} g in this portion. Mixing alone {precise plain}%."
  if !extra.isEmpty then IO.println s!"Measured aldehyde concentration in whole food gives {precise mg} mg in this portion."
  IO.println "Total polar compounds include non-oxidative material. The assay cannot determine aldehyde dose or a safe frying time."
  return 0

def evidence : IO UInt32 := do
  let some b := calibration | do
    IO.eprintln "Cannot fit the eating-rate and energy-density response from the Karl trial."
    return 1
  IO.println s!"Karl rate elasticity {b.rate} and density elasticity {b.density}. Bolhuis harder/softer rate {precise (rateRatio .harder)}."
  IO.println "Soup first course fit. The equal-mass apple arms had different next-course responses."
  let (l,h) := ProcessingGut.ratioBounds
  IO.println s!"Wellens urinary ratio of medians {fmt (ProcessingGut.foamActive/ProcessingGut.foamControl)}, graph-reading range {fmt l} to {fmt h}."
  IO.println "No sampling interval is available here. The trial reported no significant difference on that measure."
  IO.println "In ulcerative colitis the 2017 trial titrated from 100 to 200 mg/day. The 2023 trial used 2000 mg/day."
  IO.println "These small studies do not identify a safe dose, the causal effect of an additive class or cardiovascular risk."
  IO.println "Selected Korean PS80-positive food concentrations, amounts for a hypothetical 100 g portion."
  for (label,lower,average,upper) in [("ice cream",37.4,215.2,395.2),("sausage",22.5,213,374.0)] do
    let some values := [lower,average,upper].mapM fun c => dose .polysorbate80 [⟨.polysorbate80,some c,100⟩] | do
      IO.eprintln s!"Cannot calculate polysorbate-80 doses for {label} from the reported concentrations."
      return 1
    IO.println s!"{label} min / mean / max mg: {String.intercalate " / " (values.map precise)}"
  let some k := FryingTransfer.fit FryingTransfer.calibration | do
    IO.eprintln "Cannot fit the transfer of polar compounds from frying oil to food."
    return 1
  IO.println s!"Frying calibration factor {fmt k}. Grams of polar material per 100 g, measured / predicted:"
  for a in FryingTransfer.excluded do
    let some percent := a.finalLipidPct | continue
    let some y := FryingTransfer.transfer k a.initial a.bath a.fraction | do
      IO.eprintln s!"Cannot transfer the bath polar fraction to {a.item}."
      return 1
    let some mass := polarGrams 100 percent y | do
      IO.eprintln s!"Cannot compute the predicted polar mass for {a.item}."
      return 1
    let some measured := polarGrams 100 percent a.measured | do
      IO.eprintln s!"Cannot compute the measured polar mass for {a.item}."
      return 1
    IO.println s!"  {a.item} {precise measured} / {precise mass}"
  IO.println s!"Boskou deep to pan within-study trans,trans-2,4-decadienal MAE (µg/g food) mean {precise FryingTransfer.panMeanError}, bath-based {precise FryingTransfer.panTransferError}."
  IO.println s!"At 97 µg/g bath the fries rule gives {precise FryingTransfer.chipScenario} µg/g food vs chips reported 29. Different product and possible isomer mismatch, excluded from scores."
  return 0

def run (args : List String) : IO UInt32 := do
  match args with
  | ["--help"] => IO.println help; return 0
  | ["evidence"] => evidence
  | "meal" :: k :: a :: b :: t :: more => meal k a b t more
  | "dose" :: agent :: items => exposures agent items
  | "fried" :: opts => fried opts
  | _ => invalid

end CLI.UPF
