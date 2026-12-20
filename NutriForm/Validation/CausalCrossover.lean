module
public import NutriForm.Paths
public import Lean

/-! Randomized first-period and sequence contrasts in the two NIH ward trials. -/
@[expose] public section
namespace NutriForm.Validation.CausalCrossover

/-- Frozen at nine decimal digits by the source preparation. Integer values keep
    assignment-test ties exact. -/
def scale : Float := 1000000000

structure Observation where
  study : String
  endpoint : String
  unit : String
  indexFirst : Bool
  baseline : Option Int
  p1 : Option Int
  p2 : Option Int

def parseDecimal (s : String) : Option Int := do
  let [whole, fraction] := (if s.startsWith "-" then (s.drop 1).toString else s).splitOn "." | none
  guard (fraction.length == 9)
  let value := (← whole.toNat?) * 1000000000 + (← fraction.toNat?)
  return if s.startsWith "-" then -(Int.ofNat value) else Int.ofNat value

def parseField (s : String) : Option (Option Int) :=
  if s == "NA" then some none else some <$> parseDecimal s

def parse (line : String) : Option Observation := do
  let [key, name, unit, first, base, p1, p2] := line.splitOn "\t" | none
  guard (key == "UPF" || key == "LCLF")
  guard (first == "0" || first == "1")
  return ⟨key, name, unit, first == "1", ← parseField base, ← parseField p1, ← parseField p2⟩

structure Summary where
  mean : Float
  sd : Float
  n : Nat

def summarize (x : Array Int) : Option Summary := do
  guard (x.size ≥ 2)
  let y := x.map fun i => i.toFloat / scale
  let m := y.sum / y.size.toFloat
  let variance := (y.map fun v => (v - m) * (v - m)).sum / (y.size - 1).toFloat
  return ⟨m, variance.sqrt, y.size⟩

def Summary.varMean (s : Summary) : Float := s.sd * s.sd / s.n.toFloat

structure Contrast where
  estimate : Float
  se : Float
  nIndexFirst : Nat
  nReferenceFirst : Nat
  permutation : Option (Nat × Nat) := none
  effectOverPairedSD : Option Float := none

abbrev Groups := Array Int × Array Int

def groups (rows : Array Observation) (f : Observation → Option Int) : Groups :=
  (rows.filterMap fun r => if r.indexFirst then f r else none,
   rows.filterMap fun r => if r.indexFirst then none else f r)

/-- Count balanced assignments with absolute contrast at least as large as observed.
    The comparison uses the unnormalized difference of arm sums at fixed balance. -/
def countAssignments (target total : Int) (values : List Int) (remaining needed : Nat)
    (chosen : Int) : Nat × Nat :=
  if needed == 0 then
    (if (2 * chosen - total).natAbs ≥ target.natAbs then 1 else 0, 1)
  else if remaining < needed then (0, 0)
  else match values with
    | [] => (0, 0)
    | head :: tail =>
      let withHead := countAssignments target total tail (remaining - 1) (needed - 1) (chosen + head)
      let withoutHead := countAssignments target total tail (remaining - 1) needed chosen
      (withHead.1 + withoutHead.1, withHead.2 + withoutHead.2)

def permutation (x y : Array Int) : Nat × Nat :=
  let all := x ++ y
  countAssignments (x.sum - y.sum) all.sum all.toList all.size x.size 0

def between (g : Groups) (factor : Float := 1) (test : Bool := false) : Option Contrast := do
  let (x, y) := g
  let a ← summarize x
  let b ← summarize y
  let perm := if test && x.size == 10 && y.size == 10 then some (permutation x y) else none
  return ⟨factor * (a.mean - b.mean), factor.abs * (a.varMean + b.varMean).sqrt,
          a.n, b.n, perm, none⟩

def paired (g : Groups) : Option Contrast := do
  let (x, y) := g
  let s ← summarize (x ++ y.map Neg.neg)
  let dz := if s.sd > 0 then some (s.mean / s.sd) else none
  return ⟨s.mean, s.varMean.sqrt, x.size, y.size, none, dz⟩

def change (a b : Option Int) : Option Int := do
  return (← a) - (← b)

def levelSum (r : Observation) : Option Int := do
  return (← r.p1) + (← r.p2)

def baselineSD (rows : Array Observation) : Option Float := do
  let baseline := rows.filterMap Observation.baseline
  let s ← summarize baseline
  guard (s.sd > 0)
  return s.sd

def row (study endpoint unit name : String) (s : Contrast) (sd : Option Float) : String :=
  let model := if s.permutation.isSome then "balanced_10_of_20" else "NA"
  let extreme := s.permutation.map (toString ∘ Prod.fst) |>.getD "NA"
  let assignments := s.permutation.map (toString ∘ Prod.snd) |>.getD "NA"
  let p := s.permutation.map (fun (extreme, total) => toString (extreme.toFloat / total.toFloat)) |>.getD "NA"
  let std := sd.map (fun v => toString (s.estimate / v)) |>.getD "NA"
  let stdSE := sd.map (fun v => toString (s.se / v)) |>.getD "NA"
  let dz := s.effectOverPairedSD.map toString |>.getD "NA"
  s!"{study},{endpoint},{unit},{name},{s.nIndexFirst},{s.nReferenceFirst},{s.estimate},{s.se},{std},{stdSE},{dz},{model},{extreme},{assignments},{p}"

def forEndpoint (observations : Array Observation) : Option (Array String) := do
  let first ← observations[0]?
  let upf := first.study == "UPF"
  let all := groups observations fun _ => some 1
  guard (all.1.size == 10 && all.2.size == (if upf then 10 else 6))
  guard (observations.all fun r => r.study == first.study && r.endpoint == first.endpoint && r.unit == first.unit)
  let complete := observations.filter fun r => r.p1.isSome && r.p2.isSome
  let delta := groups complete fun r => change r.p1 r.p2
  let p1 ← between (groups observations Observation.p1) 1 upf
  let p2 ← between (groups observations Observation.p2) (-1) upf
  let pair ← paired delta
  let pairP1 ← between (groups complete Observation.p1)
  let pairP2 ← between (groups complete Observation.p2) (-1)
  let equalSequence ← between delta 0.5 upf
  let gap ← between (groups complete levelSum) (-1)
  let baseChange := between (groups observations fun r => change r.p1 r.baseline) 1 upf
  let baseBalance := between (groups observations Observation.baseline)
  let sd := baselineSD observations
  let reportRow name estimate := row first.study first.endpoint first.unit name estimate sd
  let rows := #[reportRow "period_1" p1, reportRow "period_2_sequence" p2,
    reportRow "paired_diet" pair, reportRow "paired_period_1" pairP1,
    reportRow "paired_period_2_sequence" pairP2, reportRow "paired_equal_sequence" equalSequence,
    reportRow "paired_period_2_minus_1" gap]
  return rows ++ (baseChange.map (reportRow "period_1_baseline_change")).toArray ++
    (baseBalance.map (reportRow "baseline_balance")).toArray

def inputHeader : String := "study\tendpoint\tunit\tindex_diet_first\tbaseline\tp1\tp2"

def outputHeader : String := "study,endpoint,unit,contrast,n_index_first,n_reference_first,estimate,se,estimate_over_baseline_sd,se_over_baseline_sd,paired_dz,assignment_model,n_extreme,n_assignments,p_assignment"

def report (rows : Array Observation) : Option (Array String) := do
  guard (!rows.isEmpty)
  let keys := (rows.map fun r => (r.study, r.endpoint)).toList.eraseDups
  let mut output := #[outputHeader]
  for (study, endpoint) in keys do
    let endpointRows := rows.filter fun r => r.study == study && r.endpoint == endpoint
    output := output ++ (← forEndpoint endpointRows)
  return output

def run : IO UInt32 := do
  let path : System.FilePath := (← NutriForm.Paths.data "build/causal-crossover/panel.tsv")
  unless ← path.pathExists do
    IO.eprintln "Run python scripts/prepare_causal_crossover.py first."
    return 2
  let lines ← IO.FS.lines path
  unless lines[0]? == some inputHeader do
    IO.eprintln "Unrecognized crossover input header."
    return 2
  let some rows := (lines.extract 1 lines.size).mapM parse | do
    IO.eprintln "Malformed crossover inputs."
    return 2
  let some output := report rows | do
    IO.eprintln "Invalid crossover roster or insufficient endpoint observations."
    return 2
  for line in output do IO.println line
  return 0

end NutriForm.Validation.CausalCrossover
