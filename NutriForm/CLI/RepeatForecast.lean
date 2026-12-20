module
public import NutriForm.Paths
public import NutriForm.Validation.AdaptiveRepeat
public import NutriForm.CLI.MealExperiment

/-! Local prediction for a second or third standardized meal. -/
@[expose] public section
namespace CLI.RepeatForecast
open NutriForm.Validation RepeatMeals AdaptiveRepeat

def header := "target\tcenter\tbaseline_slope\tstable_variance_raw\tnoise_variance"

def calibrate : IO UInt32 := do
  let some data ← load | return 2
  let some pairs := makePairs data | return 1
  IO.println header
  for t in RepeatEvidence.targets do
    let some rows := pairs.mapM (row t) | return 1
    let some groups := strata rows "deployment" | return 1
    let some p := identify (average (groups.map average)) false | return 1
    IO.println s!"{t.label}\t{p.center}\t{p.beta}\t{p.raw}\t{p.noise}"
  return 0

def readPrior (t : Target) (lines : List String) : Option Prior := do
  let heading :: data := lines | none
  guard (heading == header && data.length == 3)
  let [line] := data.filter (·.startsWith (t.label ++ "\t")) | none
  let [m,b,s,n] ← ((line.splitOn "\t").drop 1).mapM MealHistory.scalar | none
  guard (n > 0)
  return ⟨m,b,s,n⟩

def startLevel (text : String) : Option Float := do
  let g ← MealHistory.scalar text
  guard (g > 0 && g ≤ 600)
  return g - 100

def parseVisit (t : Target) (text : String) : Option (Float × Float) := do
  let [x,y] := text.splitOn "=" | none
  let g ← startLevel x
  let value ← MealHistory.scalar y
  let maxRise := 500 - g
  let valid : Bool := match t with
    | .mean => value > -(g+100)*15/16 && value ≤ maxRise*15/16
    | .peak => value ≥ 0 && value ≤ maxRise
    | .positive => value ≥ 0 && value ≤ maxRise*112.5
  guard valid
  return (g,value)

def help := "nutriform personal hierarchy repeat mean|peak|iauc FIRST_G0=RESPONSE [SECOND_G0=RESPONSE] NEXT_G0"

def scenario (args : List String) : IO UInt32 := do
  let label :: values := args | do IO.eprintln help; return 2
  let some t := MealExperiment.endpoint label | do IO.eprintln help; return 2
  let next :: history := values.reverse | do IO.eprintln help; return 2
  unless history.length == 1 || history.length == 2 do IO.eprintln help; return 2
  let some u := startLevel next | do IO.eprintln help; return 2
  let some observed := history.mapM (parseVisit t) | do IO.eprintln help; return 2
  let file ← NutriForm.Paths.data "curated/studies/hier-repeat.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln "Missing packaged repeat coefficients. Check NUTRIFORM_DATA_ROOT."
    return 2
  let some p := readPrior t ((← IO.FS.readFile file).trimAscii.toString.splitOn "\n") | return 1
  let x := RepeatEvidence.avgF (observed.map Prod.fst).toArray
  let y := RepeatEvidence.avgF (observed.map Prod.snd).toArray
  let n := history.length
  let point := p.estimate n x y u
  let radius := p.radius n
  unless point.isFinite && radius.isFinite && radius > 0 do return 1
  IO.println s!"{t.label} | completed visits {n} | personal weight {p.share n}"
  IO.println s!"Prior mean at current start {p.center+p.beta*u} | repeat forecast {point}"
  IO.println s!"Nominal 90% prediction interval [{point-radius}, {point+radius}]"
  IO.println "Unbounded model for the same standardized breakfast. Coverage varies by study. Research use only."
  return 0


end CLI.RepeatForecast
