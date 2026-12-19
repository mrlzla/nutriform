module
public import NutriForm.Insulin.Exposure
public import NutriForm.Validation.Challenges
public import NutriForm.Validation.Interactions

/-! Concurrent insulin response prediction. These data contain no clinical
events and cannot rank the long-term harms of different glucose curves. -/
@[expose] public section
namespace NutriForm.Validation.Excursions
open Insulin.Exposure Interactions

def times : List Rat := [0,15,30,45,60,90,120]

def series (xs : List Nat) : Option (List Sample) := do
  guard (xs.length == times.length)
  return List.zipWith (fun t (x : Nat) => ⟨t,(x : Rat)/10⟩) times xs

structure Row where
  person : Nat
  dose : Nat
  glucose : Metrics
  insulinNet : Rat
  glpNet : Option Rat
  deriving Repr

def row (x : Challenges.Raw) : Option Row := do
  let glucose ← analyze (← series (← x.glucose)) 0
  let insulin ← analyze (← series (← x.insulin)) 0
  let glp ← match x.activeGLP with
    | none => pure none
    | some xs => pure (some (← analyze (← series xs) 0).net)
  return ⟨x.person,x.dose,glucose,insulin.net,glp⟩

/-- Drop only explicitly absent panels. A malformed available series fails. -/
def rows : Option (List Row) :=
  (Challenges.records.filter fun x => x.glucose.isSome && x.insulin.isSome).mapM row

inductive Rule where
  | mean | dose | peak | signed | positive | both | full | incretin
  deriving Repr, DecidableEq

def Rule.label : Rule → String
  | .mean => "training mean"
  | .dose => "dose"
  | .peak => "peak rise"
  | .signed => "signed iAUC"
  | .positive => "positive iAUC"
  | .both => "peak + signed iAUC"
  | .full => "dose + peak + signed iAUC"
  | .incretin => "dose + peak + signed iAUC + active GLP-1"

def design (rule : Rule) (r : Row) : Option (List Rat) := do
  let g := r.glucose
  let d : Rat := r.dose
  match rule with
  | .mean => return [1]
  | .dose => return [1,d]
  | .peak => return [1,g.rise]
  | .signed => return [1,g.net]
  | .positive => return [1,g.positive]
  | .both => return [1,g.rise,g.net]
  | .full => return [1,d,g.rise,g.net]
  | .incretin => return [1,d,g.rise,g.net,← r.glpNet]

def fit (rule : Rule) (train : List Row) : Option (List Rat) := do
  leastSquares (← train.mapM (design rule)) (train.map (·.insulinNet))

def errors (rule : Rule) (train test : List Row) : Option (List Rat) := do
  let b ← fit rule train
  test.mapM fun r => do return (dot b (← design rule r) - r.insulinNet).abs

structure Score where
  rule : Rule
  training : Nat
  testing : Nat
  internal : Rat
  external : Rat
  deriving Repr

/-- Leave all challenges of one training participant out per fold. Test
the frozen rule on the second cohort and never refit on their results. -/
def score (rule : Rule) (rs : List Row) : Option Score := do
  let training := rs.filter (·.person ≤ 12)
  let testing := rs.filter (·.person > 12)
  guard (!training.isEmpty && !testing.isEmpty)
  let folds ← (training.map (·.person)).eraseDups.mapM fun id =>
    errors rule (training.filter (·.person != id)) (training.filter (·.person == id))
  let external ← errors rule training testing
  guard (folds.flatten.length == training.length)
  return ⟨rule,training.length,testing.length,folds.flatten.sum / training.length,
    external.sum / testing.length⟩

def scores (_ : Unit) : Option (List Score) := do
  let rs ← rows
  let primary ← [Rule.mean,.dose,.peak,.signed,.positive,.both,.full].mapM (score · rs)
  let matched := rs.filter (·.glpNet.isSome)
  return primary ++ [← score .full matched,← score .incretin matched]

/-- Paired comparisons keep all observations of a participant together.
Positive differences favor the positive-area model. -/
def differences (held : Row → Bool) : Option Rat := do
  let rs ← rows
  let train := rs.filter (·.person ≤ 12)
  let test := rs.filter fun r => r.person > 12 && held r
  guard (!test.isEmpty)
  let peaks ← errors .peak train test
  let areas ← errors .positive train test
  return (peaks.sum-areas.sum)/test.length

def personDifferences := (List.range 12).mapM fun i => differences (·.person == i+13)
def omissionDifferences := (List.range 12).mapM fun i => differences (·.person != i+13)
def doseDifferences := [10,25,75].mapM fun d => differences (·.dose == d)

end NutriForm.Validation.Excursions
