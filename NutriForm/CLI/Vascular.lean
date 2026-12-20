module
public import NutriForm.Validation.Registry
public import NutriForm.Food.Catalog
public import NutriForm.CLI.Pathways

@[expose] public section
namespace CLI.Vascular
open NutriForm NutriForm.Validation
open IR (fmt)
open IR.Pathways (precise)

def help := "nutriform diet validate vascular\n" ++
  "nutriform diet apob YEAR=MG_DL YEAR=MG_DL ...\n" ++
  "nutriform diet plaque YEARS COMPARATOR_LDL_MG_DL ACTIVE_LDL_MG_DL\n" ++
  "nutriform diet plaque path START_PAV LOSS_PP_YEAR YEARS=LDL_MG_DL ...\n" ++
  "nutriform diet dairy MATCHED_FAT_G_PER_DAY\n" ++
  "nutriform diet calcium ADDED_DAIRY_CA_MG DAILY_FAT_G BASELINE_FECAL_FAT_G\n" ++
  "nutriform diet heat FRESH_TPC_PCT LINOLEIC_PCT HOURS=CELSIUS[=REPLACEMENT_FRACTION] ...\n" ++
  "nutriform diet anisidine FRESH_VALUE LINOLEIC_PCT HOURS"

def invalid (s : String := "") : IO UInt32 := do
  if !s.isEmpty then IO.eprintln s
  IO.eprintln help
  return 2

def pair (s : String) : Option (Rat × Rat) := do
  let [x,y] := s.splitOn "=" | none
  return (← parseRat x, ← parseRat y)

def exposure (args : List String) : IO UInt32 := do
  let some pairs := args.mapM pair | invalid
  let some h := Insulin.ApoB.integrate (pairs.map fun (t,v) => ⟨t,v⟩) |
    invalid "Provide at least two measured ApoB concentrations in mg/dL at strictly increasing nonnegative years."
  IO.println s!"{pairs.length} samples over {fmt h.duration} years. Largest gap {fmt h.widestGap} years."
  IO.println s!"Cumulative ApoB {precise h.area} mg·year/dL. Time-weighted mean {precise h.average} mg/dL."
  IO.println s!"If each interval stays between its endpoint values, area spans {fmt h.lower} to {fmt h.upper} mg·year/dL."
  IO.println "Interpolates only between supplied readings. No event probability or safety threshold is calculated."
  return 0

def plaque (args : List String) : IO UInt32 := do
  match args with
  | [duration,control,active] =>
    let some [years,a,b] := [duration,control,active].mapM parseRat | invalid
    if years ≤ 0 || a ≤ 0 || b ≤ 0 then return ← invalid
    let y := Plaque.contrast years a b
    let ys := Plaque.sensitivitySlopes.map (· * (years*(b-a)))
    IO.println s!"Active minus comparator LDL-C exposure {fmt (years*(b-a))} mg·year/dL."
    IO.println s!"Modeled difference in IVUS percent atheroma volume change {precise y} percentage points."
    IO.println s!"Omit-one-training-trial envelope {precise (ys.foldl min y)} to {precise (ys.foldl max y)}."
    if years < 50/52 || years > 2 then IO.println "Extrapolation outside the imaging trial windows."
    IO.println "The model lost to the training median in both excluded trials. This is a segment-level scenario."
    return 0
  | "path" :: start :: loss :: segments =>
    let some [pav,drift] := [start,loss].mapM parseRat | invalid
    let some ps := segments.mapM pair | invalid
    if ps.isEmpty || ps.any (fun (t,ldl) => t ≤ 0 || ldl ≤ 0) then return ← invalid
    let some s := Plaque.forecast pav drift (ps.map fun (t,ldl) => ⟨t,ldl⟩) | invalid
    IO.println s!"LDL-C exposure {precise s.ldlMgDlYears} mg·year/dL over {fmt s.years} years."
    IO.println s!"Segment PAV {fmt pav}% → {precise s.pav}%. Background loss {fmt drift} pp/year is user-assumed."
    IO.println "Absolute progression is unidentified. No cardiovascular event forecast."
    return 0
  | _ => invalid

def dairy (value : String) : IO UInt32 := do
  let some g := parseRat value | invalid
  let some x := Insulin.DairyMatrix.forecast g | invalid "Use 0–50 g/day of exchanged dairy fat."
  IO.println s!"Hard cheese minus butter, {fmt g} g/day matched dairy fat. Short-term LDL-C contrast {precise x.center} mmol/L."
  IO.println s!"Zero-to-double sensitivity {precise x.low} to {precise x.high} mmol/L. Doses cluster near 40 g."
  for (label,id) in [("Cheddar","us173414"),("Butter","us173430")] do
    let some p ← Food.lookup id | do
      IO.eprintln s!"Cannot read the {label} food profile ({id}) from the catalog."
      return 1
    let some fat := (p.read "fat" .g).numeric | do
      IO.eprintln s!"The {label} food profile ({id}) is missing a numeric fat measurement in grams."
      return 1
    if fat ≤ 0 then
      IO.eprintln s!"The {label} food profile ({id}) must have a positive fat measurement to calculate the matching portion."
      return 1
    IO.println s!"  {label} amount supplying this fat: {fmt (p.basis*g/fat)} g/day ({id})."
  IO.println "Isolated contrast for matched diets. Other nutrients differ. Do not add to a fat-class forecast or convert to ApoB."
  return 0

def heatStep (arg : String) : Option Food.Oxidation.HeatStep := do
  let xs ← (arg.splitOn "=").mapM parseRat
  match xs with
  | [hours,temp] => return ⟨hours,temp,0⟩
  | [hours,temp,fresh] => return ⟨hours,temp,fresh⟩
  | _ => none

def calcium (args : List String) : IO UInt32 := do
  let some [ca,fat,base] := args.mapM parseRat | invalid
  let some b := DairyBalance.forecast ca fat base |
    invalid "Use 0–1600 mg/day added calcium and a feasible nonnegative fat balance."
  IO.println s!"Dairy calcium scenario: fecal fat {precise b.fecal} g/day, apparent absorbed fat {precise b.apparentAbsorbed} g/day."
  IO.println "Overpredicted both held-out contrasts. No correction to LDL-C or the energy ledger."
  return 0

def heating (args : List String) : IO UInt32 := do
  let ini :: lin :: ts := args | invalid
  let some [tpc,l] := [ini,lin].mapM parseRat | invalid
  let some steps := ts.mapM heatStep | invalid
  if steps.isEmpty then return ← invalid
  let some y := Food.Oxidation.forecast tpc l steps |
    invalid "TPC 0–100%, linoleic 5.72–62.29%, nonnegative hours, 170–190 °C, fresh fraction 0–1."
  let some b := Food.Oxidation.baselineForecast tpc l steps | do
    IO.eprintln "Cannot evaluate the common-rate oxidation model for this oil and heating schedule."
    return 1
  let hours := (steps.map (·.hours)).sum
  IO.println s!"After {fmt hours} hot hours and any specified oil replacement, total polar compounds {precise y} wt% vs common rate {precise b} wt%."
  if hours > 24 then IO.println "Extrapolation beyond the 24-hour calibration window."
  IO.println "The detailed TPC model lost on both excluded frying studies. No oil reuse or clinical safety rule follows."
  return 0

def anisidine (args : List String) : IO UInt32 := do
  let some [v,l,h] := args.mapM parseRat | invalid
  if v < 0 || l < 5.72 || l > 62.29 || h < 0 then return ← invalid
  let y := v+h*Food.Oxidation.fittedCompositionRate Oxidation.anisidineArms l
  let b := v+h*Food.Oxidation.fitSlope Oxidation.anisidineArms
  IO.println s!"p-anisidine value {precise y} vs common rate {precise b}. One continuous exposure near 185 °C."
  if h > 24 then IO.println "Extrapolation beyond the 24-hour calibration window."
  IO.println "Secondary oxidation assay. No temperature adjustment or clinical interpretation."
  return 0

def report : IO UInt32 := do
  let some ss := Registry.vascular | do
    IO.eprintln "Cannot assemble the vascular benchmarks from the plaque, lipid and processing studies."
    return 1
  IO.println "Excluded-study mean absolute errors, study-weighted. Compare only within rows."
  for s in ss do
    let some (_,test) := Benchmark.assess s | do
      IO.eprintln s!"Cannot score held-out vascular results for {s.name}."
      return 1
    IO.println s!"{s.name} | {s.unit} | {test.nStudies} held out"
    IO.println s!"  {s.baselineName} {precise test.baseline} → {s.mechanismName} {precise test.model}. {Registry.conclusion s test}."
  let some rot := ApoB.rotation | do
    IO.eprintln "Cannot score the ApoB models across the seven statin trials."
    return 1
  IO.println s!"ApoB trial rotation across seven statin trials: gap alone {precise rot.baseline}, gap × follow-up {precise rot.model} HR units."
  IO.println "ApoB years in these trials are estimated from one-year arm differences. Coronary composites vary."
  IO.println "CARDIA, 22 years of modeled exposure from age 18 to 40. Median ApoB area | ASCVD events per 1000 person-years thereafter"
  for q in ApoB.cardia do IO.println s!"  {fmt q.medianArea} | {precise q.rate}"
  IO.println s!"Adjusted HR {fmt ApoB.adjustedHR} per {fmt ApoB.exposureSD} mg·year/dL (95% CI 1.15–1.46)."
  IO.println "One cohort, fixed duration. No independent validation of lifetime risk. No conversion of oil chemistry or LDL-C to event risk."
  return 0

end CLI.Vascular
