module
public import NutriForm.Validation.Beverage

/-! Retrospective arm-level experiments. Fit only on the Davis cohort.
The pilot outcomes enter scoring and never enter the design or the solver. -/
@[expose] public section
namespace NutriForm.Validation.Interactions
open Insulin.Drinks

structure Exposure where
  x : Rat  -- glucose equivalents, in units of 25% of energy requirement
  y : Rat  -- fructose equivalents, same units
  deriving Repr, DecidableEq

def exposure (d : Drink) (pct : Rat := 25) : Exposure :=
  ⟨d.glucoseShare * pct/25, d.fructoseShare * pct/25⟩

structure Arm where
  dose : Exposure
  change : Rat
  deriving Repr, DecidableEq

/-- NCT01103921. Table 2 in PMID 35458210 supplies four arms. Add only
the three distinct arms from Table 2 of PMID 38201980. -/
def train : List Arm :=
  (Beverage.train.map fun p => ⟨exposure .hfcs55 p.dose, p.change⟩) ++
  [⟨exposure .sucrose, (31-36)/10⟩, ⟨exposure .fructose, (31-33)/10⟩,
   ⟨exposure .glucose, (31-32)/10⟩]

inductive Model where
  | additive | product | doseCurve | separateCurves | full
  deriving Repr, DecidableEq

def models : List Model := [.additive, .product, .doseCurve, .separateCurves]

def Model.name : Model → String
  | .additive => "additive"
  | .product => "G×F"
  | .doseCurve => "(G+F)²"
  | .separateCurves => "G² and F²"
  | .full => "full quadratic"

def features (m : Model) (p : Exposure) : List Rat :=
  let x := p.x
  let y := p.y
  [1,x,y] ++ match m with
  | .additive => []
  | .product => [x*y]
  | .doseCurve => [(x+y)^2]
  | .separateCurves => [x^2,y^2]
  | .full => [x^2,y^2,x*y]

def dot (xs ys : List Rat) := (List.zipWith (· * ·) xs ys).sum

/-- Solve XᵀWX b = XᵀWy over rationals with positive diagonal weights.
A full-column-rank real design
has a positive definite Gram matrix, hence strictly positive pivots.
Reject rank loss, empty data and ragged rows, without regularization. -/
def weightedLS (xs : List (List Rat)) (ys weights : List Rat) : Option (List Rat) := do
  let first ← xs.head?
  let n := first.length
  guard (0 < n && n ≤ xs.length && xs.length == ys.length && xs.all (·.length == n))
  guard (weights.length == ys.length && weights.all (0 < ·))
  let cols := (List.range n).map fun i => xs.map (·[i]!)
  let gram := cols.map fun c => (cols ++ [ys]).map (dot (List.zipWith (· * ·) weights c))
  let reduced ← (List.range n).foldlM (fun rows k => do
    let pivot := rows[k]![k]!
    guard (0 < pivot)
    let normalized := rows[k]!.map (· / pivot)
    return rows.zipIdx.map fun (row,i) =>
      if i == k then normalized
      else List.zipWith (fun a b => a - row[k]! * b) row normalized) gram
  return reduced.map (·[n]!)

def leastSquares (xs : List (List Rat)) (ys : List Rat) : Option (List Rat) :=
  weightedLS xs ys (List.replicate ys.length 1)

structure Fit where
  model : Model
  coeff : List Rat
  deriving Repr, DecidableEq

def Fit.predict (b : Fit) (p : Exposure) := dot (features b.model p) b.coeff

def fit (m : Model) (rows : List Arm) : Option Fit := do
  let b ← leastSquares (rows.map (features m ·.dose)) (rows.map (·.change))
  return ⟨m,b⟩

def Fit.sse (b : Fit) (rows : List Arm) :=
  (rows.map fun r => (b.predict r.dose - r.change)^2).sum

def Fit.stationary (b : Fit) (rows : List Arm) : Bool :=
  let xs := rows.map (features b.model ·.dose)
  let residual := rows.map fun r => b.predict r.dose - r.change
  (List.range b.coeff.length).all fun j => dot (xs.map (·[j]!)) residual == 0

def orange (countOligos : Bool) : Exposure :=
  let p := exposure .orange
  {p with x := p.x + if countOligos then Drink.orange.otherShare else 0}

def Fit.contrast (b : Fit) (countOligos := false) :=
  b.predict (orange countOligos) - b.predict (exposure .sucrose)

def Fit.mae (b : Fit) (countOligos := false) :=
  ((b.predict (orange countOligos) - Pilot.orangeMatsuda).abs +
    (b.predict (exposure .sucrose) - Pilot.sucroseMatsuda).abs)/2

/-- OLS is linear in y. Refit the seven unit vectors to obtain the exact
worst absolute shift of a linear functional under independent ±0.1 changes. -/
def sensitivity (m : Model) (f : Fit → Rat) : Option Rat := do
  let weights ← (List.range train.length).mapM fun i => do
    let b ← fit m (train.zipIdx.map fun (r,j) => {r with change := if i == j then 1 else 0})
    return (f b).abs
  return weights.sum / 10

/-- Zero at every point on either the HFCS ray or the 25%-energy line. -/
def aliasTerm (p : Exposure) := (11*p.x - 9*p.y)*(p.x+p.y-1)

/-- Refit both specifications at every corner of the rounding box.
These are deterministic perturbations, with no probability interpretation. -/
def roundingCases : List (List Arm) :=
  train.foldr (fun r tails => tails.flatMap fun rs =>
    [({r with change := r.change - 1/10} :: rs), ({r with change := r.change + 1/10} :: rs)]) [[]]

def roundingWins : Option (Nat × Nat) := do
  let scores ← roundingCases.mapM fun rows => do
    let a ← fit .additive rows
    let b ← fit .product rows
    return (decide (b.mae < a.mae), decide ((b.contrast - Pilot.contrast).abs <
      (a.contrast - Pilot.contrast).abs))
  return ((scores.filter Prod.fst).length, (scores.filter Prod.snd).length)

end NutriForm.Validation.Interactions
