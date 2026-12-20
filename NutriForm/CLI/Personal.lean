module
public import NutriForm.Paths
public import NutriForm.Validation.MealInput
public import NutriForm.CLI.RepeatForecast
public import NutriForm.Validation.LocalCoverage
public import NutriForm.Validation.AdaptiveIntake
public import NutriForm.Validation.MealSequence
public import NutriForm.Validation.GastricFood
public import NutriForm.Validation.PriorDay
public import NutriForm.Validation.PersonalTransfer
public import NutriForm.Validation.MealPairs
public import NutriForm.CLI.MealOptions
public import NutriForm.Validation.PersonalProcessing
public import NutriForm.Validation.ExerciseTiming
public import NutriForm.CLI.PersonalDays
public import NutriForm.Validation.PersonalMarkers
public import NutriForm.Validation.GlucoseUpdate

@[expose] public section
namespace CLI.Personal
open NutriForm.Validation PersonalGlucose PersonalTransfer

def hierarchyHelp := "nutriform personal hierarchy glucose | glucose-parameters | bands | coverage | calibrate | forecast HISTORY.tsv\n" ++
  "nutriform personal hierarchy repeats | repeat-parameters | repeat-calibrate | intake | intake-parameters | intake-certificates\n" ++
  RepeatForecast.help

def hierarchy : List String → IO UInt32
  | ["glucose"] => AdaptiveGlucose.run
  | ["glucose-parameters"] => AdaptiveGlucose.runParameters
  | ["bands"] => AdaptiveBands.run
  | ["coverage"] => LocalCoverage.run
  | ["calibrate"] => AdaptiveBands.calibrate
  | ["forecast",path] => AdaptiveBands.scenario path
  | ["repeats"] => AdaptiveRepeat.run
  | ["repeat-parameters"] => AdaptiveRepeat.run true
  | ["repeat-calibrate"] => RepeatForecast.calibrate
  | "repeat" :: args => RepeatForecast.scenario args
  | ["intake"] => AdaptiveIntake.run
  | ["intake-parameters"] => AdaptiveIntake.runParameters
  | ["intake-certificates"] => AdaptiveIntake.runAudit
  | [] | ["--help"] => do IO.println hierarchyHelp; return 0
  | _ => do IO.eprintln hierarchyHelp; return 2

def help := hierarchyHelp ++ "\n" ++ "nutriform personal glucose | mass | intake | intake-certificates | update-certificates | markers | trajectory | calibrate | certificates | forecast HISTORY.tsv\n" ++
  "nutriform personal context | pairs | context-fit | compare OPTIONS.tsv\n" ++
  "nutriform personal processing [COMPARISON REFERENCE] | exercise [MEAN_MG_DL START_MIN DURATION_MIN]\n" ++
  "nutriform personal repeats [noise|peers|third] | sequence [WINDOW_MIN ORDER1 ORDER2] | digestion [COMPARISON]\n" ++
  "nutriform personal prior-day [scenario FEATURE HISTORY.tsv]\n" ++
  MealExperiment.help ++ "\nnutriform personal repeats calibrate\n" ++
  "nutriform personal daily-fit | daily RESTING_KCAL FAT_KG DAILY.tsv"

def modelHeader := "target\tprior\tpenalty\tcontext\tdecay\tradius\tmae\tconstant\tpre\ttrend\tcarbs"

def exportFit (target : Target) (f : Fit) : String :=
  String.intercalate "\t" ([target.label,toString f.rule.shift,toString f.rule.slopes,
    toString f.rule.context,toString f.rule.decay,toString f.radius,toString f.sourceMAE] ++
    f.population.toList.map toString)

def certificates : IO UInt32 := do
  let some data ← loadPanel | return 2
  let mut lines := #["excluded,target,rows,coefficient,fitted_bits,error_1e18"]
  for excluded in MealHistory.studies ++ ["deployment"] do
    let train := data.filter (·.study != excluded)
    for target in [Target.average,.peak] do
      let some result := MealHistory.certifiedFit (reference train target) excluded | do
        IO.eprintln s!"{excluded}, {target.label}: population fit or coefficient verification failed"
        return 1
      for i in List.finRange result.coefficients.size do
        let bits := result.coefficients[i.val].toBits
        lines := lines.push s!"{excluded},{target.label},{train.size},{i.val},{bits},{result.certificate.units i}"
  for line in lines do IO.println line
  return 0

def calibrate : IO UInt32 := do
  let some data ← loadPanel | return 2
  let some avg := fit data "deployment" .average | do
    IO.eprintln "Cannot calibrate the personal two-hour mean glucose model."
    return 1
  let some peak := fit data "deployment" .peak | do
    IO.eprintln "Cannot calibrate the personal peak glucose model."
    return 1
  IO.println modelHeader
  IO.println (exportFit .average avg)
  IO.println (exportFit .peak peak)
  return 0

def flag : String → Option Bool
  | "true" => some true
  | "false" => some false
  | _ => none

def parseFit (target : Target) (line : String) : Option Fit := do
  let [label,a,b,c,d,r,m,x,y,z,w] := line.splitOn "\t" | none
  let [shift,slopes,radius,mae] ← [a,b,r,m].mapM MealHistory.scalar | none
  guard (target.label == label && shift > 0 && slopes > 0 && radius > 0 && mae > 0)
  let pop ← [x,y,z,w].mapM MealHistory.scalar
  return ⟨pop.toArray,none,⟨shift,slopes,← flag c,← flag d⟩,radius,mae⟩

abbrev History := MealInput.History
def parseHistory (line : String) := (MealInput.parse line).toOption

structure Track where
  model : Fit
  profile : Profile
  absError : Float

def start (f : Fit) : Option Track := do
  return ⟨f, ← Profile.start f.population f.rule,0⟩

def learn (t : Track) (x : Input) (observed : Float) : Option Track := do
  let p ← t.profile.next x
  let state ← observe p observed
  return ⟨t.model,{t.profile with state},t.absError+(observed-p.estimate).abs⟩

structure Result where
  population : Float
  personal : Float
  radius : Option Float
  deriving Repr

def next (t : Track) (x : Input) : Option Result := do
  let p ← t.profile.next x
  let n := t.profile.state.count
  return ⟨p.population,p.estimate,
    if n == 0 then none else some (personalRadius t.model n t.absError)⟩

/-- Each file is one recording from one person. Only its final row can
    request a prediction. Never pool histories from multiple people. -/
def predict (avg peak : Fit) (rows : Array History) : Option (Result × Result) := do
  let last ← rows.back?
  guard last.y.isNone
  let mut a ← start avg
  let mut b ← start peak
  for r in rows.pop do
    let y ← r.y
    a ← learn a r.x y.meanRise
    b ← learn b r.x y.peakRise
  return (← next a last.x,← next b last.x)

def describe (name : String) (r : Result) : String :=
  let interval := match r.radius with
    | none => "no previous meals for an error band"
    | some h => s!"exploratory band {r.personal-h} to {r.personal+h}"
  s!"{name} predicted change {r.personal} mg/dL (population {r.population}, {interval})"

def fileLines (file : String) : IO (List String) := do
  let text ← IO.FS.readFile file
  return (text.trimAscii.toString.splitOn "\n").map (·.trimAscii.toString)

def forecastFile (path : String) (alternatives := false) : IO UInt32 := do
  let file ← NutriForm.Paths.data "curated/studies/personal-glucose.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing packaged personal glucose model. Check NUTRIFORM_DATA_ROOT."
    return 2
  let [h,s,t] ← fileLines file | do
    IO.eprintln s!"{file}: expected a header and two fitted models"
    return 1
  unless h == modelHeader do IO.eprintln s!"{file}:1: unexpected model columns"; return 1
  let some avg := parseFit .average s | do IO.eprintln s!"{file}:2: invalid mean model"; return 1
  let some peak := parseFit .peak t | do IO.eprintln s!"{file}:3: invalid peak model"; return 1
  if alternatives then return ← MealOptions.run path avg peak
  let some records ← MealInput.read path | return 2
  let some (a,b) := predict avg peak records | do
    IO.eprintln s!"{path}: the personal glucose model could not update from this meal history"
    return 1
  IO.println s!"Research forecast after {records.size-1} completed meals. Relative to the pre-meal mean."
  IO.println (describe "Two-hour mean" a)
  IO.println (describe "Sampled peak" b)
  if b.personal < a.personal then IO.println "Independent forecasts disagree on ordering. Treat this forecast as unreliable."
  IO.println "No dosing guidance. These bands have variable coverage across cohorts."
  return 0

def run (args : List String) : IO UInt32 := do
  match args with
  | "hierarchy" :: args => hierarchy args
  | "experiment" :: args => MealExperiment.run args
  | ["repeats","calibrate"] => MealExperiment.models
  | "repeats" :: "predict" :: args => MealExperiment.scenario args
  | ["repeats"] => RepeatMeals.run
  | ["repeats","noise"] => RepeatEvidence.run false
  | ["repeats","third"] => RepeatEvidence.run false true
  | ["repeats","peers"] => RepeatEvidence.run true
  | ["sequence"] => MealSequence.run
  | "sequence" :: more => MealSequence.scenario more
  | "digestion" :: more => GastricFood.scenario more
  | ["prior-day"] => PriorDay.run
  | ["prior-day","scenario",feature,path] => PriorDay.runScenario feature path
  | ["context-fit"] => MealOptions.exportModels
  | ["compare",path] => forecastFile path true
  | ["processing"] => PersonalProcessing.run
  | "processing" :: rest => PersonalProcessing.scenario rest
  | ["exercise"] => ExerciseTiming.run
  | "exercise" :: rest => ExerciseTiming.scenario rest
  | ["pairs"] => MealPairs.run
  | ["context"] => ContextTransfer.run
  | ["glucose"] => PersonalTransfer.run
  | ["mass"] => do PersonalMass.run (← NutriForm.Paths.data "build/feeding/personal_mass.tsv")
  | ["intake"] => PersonalIntake.run
  | ["intake-certificates"] => PersonalIntake.runAudit
  | ["update-certificates"] => GlucoseUpdate.runAudit
  | ["markers"] => PersonalMarkers.run
  | ["trajectory"] => PersonalTrajectory.run
  | ["daily-fit"] => PersonalDays.exportModels
  | ["daily",k,f,path] => PersonalDays.run k f path
  | ["calibrate"] => calibrate
  | ["certificates"] => certificates
  | ["forecast",path] => forecastFile path
  | ["--help"] => IO.println help; return 0
  | _ => IO.eprintln help; return 2

end CLI.Personal
