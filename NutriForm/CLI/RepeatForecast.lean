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
  let some pairs := makePairs data | do
    IO.eprintln "Repeat calibration requires same-food visits at least 720 minutes apart."
    return 1
  IO.println header
  for t in RepeatEvidence.targets do
    let some rows := pairs.mapM (row t) | do
      IO.eprintln s!"Cannot compute {t.label} from a paired glucose trace."
      return 1
    let some groups := strata rows "deployment" | do
      IO.eprintln s!"Cannot pool {t.label} for repeat calibration. Each included study needs at least two participants."
      return 1
    let some p := identify (average (groups.map average)) false | do
      IO.eprintln s!"Cannot estimate the {t.label} repeat variance and baseline slope. Check within-pair variation."
      return 1
    IO.println s!"{t.label}\t{p.center}\t{p.beta}\t{p.raw}\t{p.noise}"
  return 0

def readPrior (t : Target) (lines : List String) : Except String Prior := do
  unless lines.head? == some header do throw "1: unexpected repeat calibration columns"
  let data := lines.drop 1
  unless data.length == 3 do throw " expected three repeat calibration records after the header"
  let [(line,i)] := data.zipIdx.filter (fun (line,_) => line.startsWith (t.label ++ "\t")) |
    throw s!" expected one repeat calibration record for {t.label}"
  let some [m,b,s,n] := ((line.splitOn "\t").drop 1).mapM MealHistory.scalar |
    throw s!"{i+2}: invalid repeat coefficients for {t.label}"
  unless n > 0 do throw s!"{i+2}: repeat noise variance for {t.label} must be positive"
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
  let some u := startLevel next | do
    let detail := if (MealHistory.scalar next).isSome then s!" '{next}'" else ""
    IO.eprintln s!"Invalid next fasting glucose{detail}. Use more than 0 and at most 600 mg/dL."
    return 2
  let mut observed := []
  for (visit,i) in history.reverse.zipIdx do
    let some pair := parseVisit t visit | do
      IO.eprintln s!"Invalid history visit {i+1} for {label}. Provide fasting glucose above 0 and at most 600 mg/dL and a feasible response as G0=RESPONSE."
      return 2
    observed := pair :: observed
  let file ← NutriForm.Paths.data "curated/studies/hier-repeat.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing packaged repeat coefficients. Check NUTRIFORM_DATA_ROOT."
    return 2
  let prior := readPrior t ((← IO.FS.readFile file).trimAscii.toString.splitOn "\n")
  let .ok p := prior | do
    if let .error msg := prior then IO.eprintln s!"{file}:{msg}"
    return 1
  let x := RepeatEvidence.avgF (observed.map Prod.fst).toArray
  let y := RepeatEvidence.avgF (observed.map Prod.snd).toArray
  let n := history.length
  let point := p.estimate n x y u
  let radius := p.radius n
  unless point.isFinite && radius.isFinite && radius > 0 do
    IO.eprintln s!"{file}: {t.label} repeat coefficients did not yield a finite estimate and positive interval."
    return 1
  IO.println s!"{t.label} | completed visits {n} | personal weight {p.share n}"
  IO.println s!"Prior mean at current start {p.center+p.beta*u} | repeat forecast {point}"
  IO.println s!"Nominal 90% prediction interval [{point-radius}, {point+radius}]"
  IO.println "Unbounded model for the same standardized breakfast. Coverage varies by study. Research use only."
  return 0


end CLI.RepeatForecast
