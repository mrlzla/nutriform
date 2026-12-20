module
public import NutriForm.Validation.AdaptiveProcessing
public import NutriForm.CLI.UPF

@[expose] public section
namespace CLI.Adaptation
open NutriForm NutriForm.Validation
open IR.Pathways (precise)

def help := "nutriform diet validate adaptation [csv|rows|comparators]\n" ++
  "nutriform diet adapt energy DAYS KCAL_CHANGE_PER_DAY\n" ++
  "nutriform diet adapt protein DAYS REFERENCE_DAILY_KCAL NEW_PROTEIN_ENERGY_PCT\n" ++
  "nutriform diet adapt appetite WEIGHT_LOSS_PCT WHEY_PROTEIN_G MINUTES\n" ++
  "nutriform diet adapt mitochondria TRAINING_DAYS DAYS_OFF\n" ++
  "nutriform diet adapt heat CELSIUS MINUTES\n" ++
  "nutriform diet adapt surface cml|cel|mg-h1 GRAMS BROWNED_FRACTION SURFACE_WATER_FRACTION SURFACE_MG_PER_DRY_KG CORE_WATER_FRACTION CORE_MG_PER_DRY_KG\n" ++
  "nutriform diet adapt feedback LOG_CRP_Z LOG_HOMA_Z"

def invalid : IO UInt32 := do IO.eprintln help; return 2

def validate (args : List String) : IO UInt32 := do
  if args == ["comparators"] then
    let some scores := MitoAdaptation.competitorScores | do
      IO.eprintln "Cannot score the mitochondrial adaptation comparators on the held-out studies."
      return 1
    IO.println "alternative,alternative_mae,model_mae,groups"
    for (name,r) in scores do
      IO.println (CLI.UPF.csv [name,CLI.UPF.fmt r.baseline,CLI.UPF.fmt r.model,toString r.nStudies])
    return 0
  unless [[],["rows"],["csv"]].contains args do return ← invalid
  let some ss := AdaptiveProcessing.suites.get | do
    IO.eprintln "Cannot assemble the adaptation benchmarks from the energy, appetite and assay fits."
    return 1
  CLI.UPF.render ss args false

def energy (r : AdaptiveProcessing.Projection) : IO Unit := do
  IO.println s!"Intake change {precise r.intake} kcal/day from maintenance."
  IO.println s!"Adaptive weight change {precise r.adaptive.weightKg} kg and fat change {precise r.adaptive.fatKg} kg."
  IO.println s!"Mass and thermic feedback alone {precise r.massOnly.weightKg} kg weight and {precise r.massOnly.fatKg} kg fat."
  IO.println "Experimental group changes. The model omits short-term fluid shifts."

def appetite (loss grams : Rat) (minutes : Nat) : IO UInt32 := do
  unless loss ≥ 0 && loss ≤ 17 && grams ≥ 0 && grams ≤ 70 && minutes ≤ 180 do return ← invalid
  IO.println "Percent changes. Fasting uses weight loss. Meal responses use liquid whey."
  for h in [AppetiteDynamics.Hormone.glp1,.pyy,.cck,.ghrelin,.leptin] do
    let y := AppetiteDynamics.fastingChange h loss
    let acute := match AppetiteDynamics.wheyPulse h grams with
      | some p => s!"{precise (p.at minutes)}% of fasting"
      | none => "no acute fit"
    IO.println s!"{h.label} fasting {precise y}%, meal {acute}"
  let whey := AppetiteDynamics.wheyServing grams AppetiteDynamics.hallWhey
  let casein := AppetiteDynamics.caseinServing grams AppetiteDynamics.hallCasein
  IO.println s!"Whey vs casein estimated next-meal displacement {precise (AppetiteDynamics.sourceDisplacementKJ whey casein minutes)} kJ."
  IO.println "Source transfer performed poorly. No hormone-to-intake conversion is assumed."
  return 0

def mitochondria (days off : Nat) : IO UInt32 := do
  unless days ≤ 84 && off ≤ 21 do return ← invalid
  let some oxygen := MitoAdaptation.trainingChange 45 56 days 28 | do
    IO.eprintln s!"Cannot project muscle oxygen flux after {days} days of training."
    return 1
  let some atp := MitoAdaptation.trainingChange (100*(12.4/7.5-1)) 42 days 28 | do
    IO.eprintln s!"Cannot project ATP production after {days} days of training."
    return 1
  let some retained := MitoAdaptation.retainedChange atp 0.914 off | do
    IO.eprintln s!"Cannot project ATP retention after {off} days off."
    return 1
  IO.println s!"Lipid-supported muscle oxygen flux after training {precise oxygen}% change."
  IO.println s!"Mixed-substrate ATP production after training {precise atp}% change, after break {precise retained}%."
  IO.println "Separate exercise assays. Combined training and detraining projection is experimental. No food effect estimated."
  return 0

def run (args : List String) : IO UInt32 := do
  match args with
  | ["energy",d,k] => do
    let some r := (do AdaptiveProcessing.project (← d.toNat?) (← parseRat k)) | return ← invalid
    energy r
  | ["protein",d,k,p] => do
    let some r := (do AdaptiveProcessing.protein (← d.toNat?) (← parseRat k) (← parseRat p)) | return ← invalid
    IO.println "Relative to 15% protein energy. The 12-day trials tested intake only. Body changes are extrapolations."
    energy r
  | ["appetite",w,g,m] => do
    let some [loss,grams] := [w,g].mapM parseRat | return ← invalid
    let some minutes := m.toNat? | return ← invalid
    return ← appetite loss grams minutes
  | ["mitochondria",d,m] => do
    let some days := d.toNat? | return ← invalid
    let some off := m.toNat? | return ← invalid
    return ← mitochondria days off
  | ["heat",c,m] => do
    let some [temp,t] := [c,m].mapM (fun x => (parseRat x).map Food.Processing.toFloat) | return ← invalid
    let some cml := DietaryGlycation.formed .cml temp t | return ← invalid
    let some cel := DietaryGlycation.formed .cel temp t | return ← invalid
    IO.println s!"Estimated formation in sealed ground beef including juices. CML {cml} and CEL {cel} mg/kg above initial content."
    IO.println "Laboratory heating model only. No cooking safety or clinical inference."
  | ["surface",s,g,b,w1,x,w2,y] => do
    let kind ← match s with
      | "cml" => pure DietaryGlycation.Species.cml
      | "cel" => pure .cel
      | "mg-h1" => pure .mgH1
      | _ => return ← invalid
    let some [a,f,u,z,v,q] := [g,b,w1,x,w2,y].mapM parseRat | return ← invalid
    let some p := DietaryGlycation.portion kind a f ⟨u,some z⟩ ⟨v,some q⟩ | return ← invalid
    let some mass := DietaryGlycation.ingestedMg kind [p] | do
      IO.eprintln s!"Cannot compute ingested {s} from the supplied surface and core assays."
      return 1
    IO.println s!"{s} in the portion {precise mass} mg from supplied dry-mass assays. Absorbed amount unknown."
  | ["feedback",x,y] => do
    let some [a,b] := [x,y].mapM parseRat | return ← invalid
    let some p := InflammatoryFeedback.bogalusa | do
      IO.eprintln "The Bogalusa estimates do not define a feedback model."
      return 1
    let z := InflammatoryFeedback.advance p ⟨a,b⟩
    IO.println s!"Bogalusa interval, standardized log scores. CRP {precise z.crpZ}, HOMA-IR {precise z.homaZ}."
    IO.println "External check covers cross-lag coefficients only. Inputs must use the study scale."
  | _ => return ← invalid
  return 0

end CLI.Adaptation
