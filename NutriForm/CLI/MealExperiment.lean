module
public import NutriForm.Paths
public import NutriForm.Validation.RepeatEvidence
public import NutriForm.Validation.DiabetesLong

/-! Local two-condition blocks with one preselected endpoint. Each input
row is one visit, and a block is complete only after both conditions. -/
@[expose] public section
namespace CLI.MealExperiment
open NutriForm.Validation RepeatMeals

def help := "nutriform personal experiment plan BLOCKS mean|peak|iauc\n" ++
  "nutriform personal experiment analyze LOCAL.tsv\n" ++
  "nutriform personal repeats predict mean|peak|iauc FIRST_RESPONSE FIRST_G0 REPEAT_G0"

def endpoint : String → Option Target
  | "mean" => some .mean
  | "peak" => some .peak
  | "iauc" => some .positive
  | _ => none

def columns := "block\tday\tarm\tendpoint\tg0\tg15\tg30\tg45\tg60\tg75\tg90\tg105\tg120"

def plan (n : Nat) (name : String) : IO UInt32 := do
  unless n ≥ 2 && n ≤ 100 && (endpoint name).isSome do IO.eprintln help; return 2
  IO.println columns
  for i in [:n] do
    let flip ← IO.rand 0 1
    for j in [:2] do
      let arm := if flip == j then "A" else "B"
      IO.println (String.intercalate "\t" ([toString (i+1),toString (2*i+j+1),arm,name] ++
        List.replicate 9 "NA"))
  return 0

structure Reading where
  block : Nat
  day : Nat
  armB : Bool
  endpoint : Target
  value : Float
  deriving Inhabited

def parse (line : String) : Option Reading := do
  let k :: day :: arm :: name :: values := line.trimAscii.toString.splitOn "\t" | none
  let t ← endpoint name
  let b ← k.toNat?
  let d ← day.toNat?
  guard (b > 0 && d > 0 && (arm == "A" || arm == "B"))
  let x ← outcome t (← values.toArray.mapM MealHistory.scalar)
  return ⟨b,d,arm == "B",t,x⟩

/-- Two-sided binomial sign test. Discard exact ties for the p-value. -/
def twoTail (n stop : Nat) : Rat := Id.run do
  let mut term := 1
  let mut acc := 1
  for j in [:min n stop] do
    term := term * (n-j) / (j+1)
    acc := acc + term
  return min 1 (mkRat (2*acc : Nat) (2^n))

def signP (plus minus : Nat) := twoTail (plus+minus) (min plus minus)

/-- Central order-statistic interval for the median paired difference. -/
def medianBand (sorted : Array Float) : Option (Float × Float) := Id.run do
  let mut result := none
  for i in [:sorted.size/2] do
    if twoTail sorted.size i > 1/20 then break
    result := some (sorted[i]!,sorted[sorted.size-1-i]!)
  return result

def median (xs : Array Float) := (xs[(xs.size-1)/2]!+xs[xs.size/2]!)/2

def sd (xs : Array Float) : Float :=
  let center := MealHistory.mean xs
  ((xs.map fun x => (x-center)*(x-center)).sum / Float.ofNat (xs.size-1)).sqrt

def analyze (data : Array Reading) : Option (List String) := do
  guard (data.size ≥ 4 && data.size ≤ 200 && data.size % 2 == 0)
  let t := data[0]!.endpoint
  let mut a := #[]
  let mut b := #[]
  let mut ab := #[]
  let mut ba := #[]
  let mut previous := 0
  for i in [:data.size/2] do
    let x := data[2*i]!
    let y := data[2*i+1]!
    guard (x.endpoint == t && y.endpoint == t && x.block == i+1 && y.block == i+1 &&
       x.day > previous && y.day > x.day && x.armB != y.armB)
    previous := y.day
    let (left,right) := if x.armB then (y.value,x.value) else (x.value,y.value)
    a := a.push left
    b := b.push right
    if x.armB then ba := ba.push (right-left) else ab := ab.push (right-left)
  let d := (b.zipWith (· - ·) a).qsort (· < ·)
  let plus := d.countP (· > 0.00000001)
  let minus := d.countP (· < -0.00000001)
  let band := match medianBand d with
    | none => "Too few blocks for a finite two-sided 95% median interval."
    | some (l,h) => s!"95% median interval [{l}, {h}]"
  let meanIf := fun xs => if Array.isEmpty xs then "NA" else toString (MealHistory.mean xs)
  let p := signP plus minus
  let showP := if p < 1/1000000 then "<0.000001" else DiabetesLong.decimal 6 p
  return [s!"{t.label} | {d.size} paired blocks | B minus A",
    s!"A mean {MealHistory.mean a}, within-condition SD {sd a}",
    s!"B mean {MealHistory.mean b}, within-condition SD {sd b}",
    s!"Paired mean {MealHistory.mean d}, SD {sd d}, median {median d}",
    band, s!"B higher {plus}, lower {minus}, ties {d.size-plus-minus}, exact two-sided sign p {showP}",
    s!"Mean B minus A when A came first {meanIf ab}, when B came first {meanIf ba}",
    "Independent complete blocks and a prespecified endpoint are assumed. Drift and carryover can distort this comparison."]

def run (args : List String) : IO UInt32 := do
  match args with
  | ["plan",n,t] => do
    let some count := n.toNat? | do
      IO.eprintln s!"Invalid block count '{n}'. Use an integer from 2 to 100."
      return 2
    plan count t
  | ["analyze",file] => do
    unless ← System.FilePath.pathExists file do IO.eprintln s!"{file}: missing local experiment"; return 2
    let lines := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n"
    unless (lines.head?.map (·.trimAscii.toString)) == some columns do
      IO.eprintln s!"{file}:1: expected experiment columns {columns}"
      return 2
    let mut readings := #[]
    for line in lines.drop 1 do
      let some visit := parse line | do
        IO.eprintln s!"{file}:{readings.size+2}: invalid visit. Check block, day, arm, endpoint and the nine glucose readings."
        return 2
      readings := readings.push visit
    let some results := analyze readings | do
      IO.eprintln s!"{file}: expected 2–100 complete chronological A/B blocks with one endpoint."
      return 2
    for line in results do IO.println line
    return 0
  | _ => IO.eprintln help; return 2

def models : IO UInt32 := do
  let some data ← load | return 2
  let some pairs := makePairs data | do
    IO.eprintln "Repeat calibration requires same-food visits at least 720 minutes apart."
    return 2
  for t in RepeatEvidence.targets do
    let some samples := pairs.mapM (sample t) | do
      IO.eprintln s!"Cannot compute {t.label} from a paired glucose trace."
      return 1
    let some b := fit samples "pooled" false | do
      IO.eprintln s!"Cannot fit the pooled {t.label} repeat model. Check the number and variation of pairs."
      return 1
    IO.println (String.intercalate "\t" [t.label,toString b.center,toString b.intercept,
      toString b.previous,toString b.baseline,toString b.noise90])
  return 0

def scenario (args : List String) : IO UInt32 := do
  let [name,a,b,c] := args | do IO.eprintln help; return 2
  let some t := endpoint name | do IO.eprintln help; return 2
  let some first := MealHistory.scalar a | do
    IO.eprintln s!"Invalid first response '{a}'. Use a finite number."
    return 2
  let some [start,now] := [b,c].mapM MealHistory.scalar | do
    IO.eprintln s!"Invalid fasting glucose in '{b}' or '{c}'. Use finite numbers."
    return 2
  unless start > 0 && now > 0 && start ≤ 600 && now ≤ 600 do
    IO.eprintln "Both fasting glucose values must be above 0 and at most 600 mg/dL."
    return 2
  unless (if t == .mean then first+start > 0 && first+start ≤ 600 else first ≥ 0) do
    IO.eprintln (if t == .mean then "First response plus first fasting glucose must be above 0 and at most 600 mg/dL."
      else s!"The first {name} response must be nonnegative.")
    return 2
  let file ← NutriForm.Paths.data "curated/studies/repeat-model.tsv"
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing packaged repeat calibration. Check NUTRIFORM_DATA_ROOT."
    return 2
  let lines := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n"
  let [(line,i)] := lines.zipIdx.filter (fun (line,_) => line.startsWith (t.label ++ "\t")) | do
    IO.eprintln s!"{file}: expected one repeat calibration record for {t.label}"
    return 1
  let some [center,intercept,prior,baseline,radius] :=
    ((line.splitOn "\t").drop 1).mapM MealHistory.scalar | do
    IO.eprintln s!"{file}:{i+1}: invalid repeat coefficients for {t.label}"
    return 1
  let y := predict ⟨center,intercept,prior,baseline,radius⟩ first (now-start)
  unless y.isFinite do
    IO.eprintln s!"{file}:{i+1}: the {t.label} repeat coefficients and supplied glucose values yielded a nonfinite forecast"
    return 2
  IO.println s!"{t.label} | earlier {first} | repeat forecast {y}"
  IO.println s!"90th percentile of observed absolute same-food differences {radius} (pooled study reference)."
  IO.println "A descriptive retest model for standardized breakfasts. The population gap is not a personal prediction interval."
  return 0

#guard signP 6 0 == 1/32
#guard signP 2 2 == 1
#guard signP 0 0 == 1
#guard (medianBand #[1,2,3,4,5]).isNone
#guard medianBand #[1,2,3,4,5,6] == some (1,6)

end CLI.MealExperiment
