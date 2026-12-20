module
public import NutriForm.Paths
public import NutriForm.Validation.CausalHeterogeneity
public import NutriForm.Validation.CausalCrossover
public import NutriForm.Validation.CausalLipids
public import NutriForm.Validation.CausalExternal
public import NutriForm.Validation.PrediabetesTrial
public import NutriForm.Validation.JointAssignment

@[expose] public section
namespace CLI.Causal
open NutriForm.Validation TrialEffects DietTransport

def help := "nutriform ir causal effects | joint | transport | modifiers | crossover | external\n" ++
  "nutriform ir causal placebo | pancreas | export-wang (refresh the two Wang tables)\n" ++
  "nutriform ir causal calibrate | contrast OUTCOME COHORT_BASELINE_MEAN"

def header := "study\tweek\toutcome\tunit\tn\tcenter\tsource_effect\tinteraction\toverlap_min\toverlap_max"

def calibrate : IO UInt32 := do
  let some rows ← load | return 2
  IO.println header
  for d in primary do
    for e in ["homa","bcaa"] ++ markers do
      let g := paired d e rows
      if g.isEmpty then continue
      let some m := DietTransport.calibrate g | do
        IO.eprintln s!"Cannot fit the {e} treatment contrast for {d.study}, week {d.week}. Check both arms and their baseline variation."
        return 1
      let info := s!"{d.study}\t{d.week}\t{e}\t{unit e}\t{g.size}\t{m.center}\t{m.effect}"
      IO.println s!"{info}\t{m.interaction}\t{m.lower}\t{m.upper}"
  return 0

def describe (outcome : String) (x : Float) (line : String) : Option String := do
  let [s,t,e,u,n,b,m,h,l,r] := line.splitOn "\t" | none
  guard (e == outcome && u == unit e)
  let [center,shift,slope,lo,hi] ← [b,m,h,l,r].mapM MealHistory.scalar | none
  let v := shift + slope*(x-center)
  guard v.isFinite
  let note := if x < lo || x > hi then " [outside two-arm baseline overlap]" else ""
  return s!"{s}, week {t}, n={n} | predicted group contrast {v} {u}{note}"

def contrast (e value : String) : IO UInt32 := do
  unless (["homa","bcaa"] ++ markers).contains e do IO.eprintln help; return 2
  let some x := MealHistory.scalar value | do
    IO.eprintln s!"Invalid cohort baseline mean '{value}' for {e}. Use a finite number."
    return 2
  unless x ≥ 0 && (e != "lpir" || x ≤ 100) && (e != "liver" || x ≤ 100) do
    let range := if e == "lpir" || e == "liver" then "between 0 and 100" else "nonnegative"
    IO.eprintln s!"The {e} cohort baseline mean must be {range}; received {value}."
    return 2
  let path ← NutriForm.Paths.data "curated/studies/causal-diets.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing packaged diet fits. Check NUTRIFORM_DATA_ROOT."
    return 2
  let lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n"
  unless lines.head? == some header do
    IO.eprintln s!"{path}:1: unexpected diet-fit columns"
    return 1
  let rows := (lines.drop 1).zipIdx.filter fun (line,_) => (line.splitOn "\t")[2]? == some e
  if rows.length < 2 then
    IO.eprintln s!"{path}: {e} lacks a second fitted trial. See the single-trial measurements in the effects report."
    return 2
  let mut descriptions := #[]
  for (line,i) in rows do
    let some description := describe e x line | do
      IO.eprintln s!"{path}:{i+2}: invalid {e} fit units or coefficients for the requested baseline"
      return 1
    descriptions := descriptions.push description
  IO.println s!"{e} | lower-carbohydrate assignment minus the trial comparator at cohort baseline mean {x}"
  for line in descriptions do IO.println line
  IO.println "Comparators and follow-up periods differ. These estimates are exploratory group comparisons only."
  return 0

def run : List String → IO UInt32
  | ["effects"] => TrialEffects.run
  | ["joint"] => JointAssignment.run
  | ["transport"] => DietTransport.run
  | ["modifiers"] => CausalHeterogeneity.run
  | ["crossover"] => CausalCrossover.run
  | ["external"] => CausalExternal.run
  | ["placebo"] => PrediabetesTrial.run false
  | ["pancreas"] => PrediabetesTrial.run true
  | ["export-wang"] => CausalLipids.run
  | ["calibrate"] => calibrate
  | ["contrast",e,x] => contrast e x
  | [] | ["--help"] => do IO.println help; return 0
  | _ => do IO.eprintln help; return 2

end CLI.Causal
