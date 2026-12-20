module

/-! Shared floating-point routines. Numerical checks are in Tests.lean and
    the independent NumPy regressions. None of these algorithms is certified. -/
@[expose] public section
namespace NutriForm.Statistics
abbrev Vector := Array Float

/-- Caller supplies a nonempty sample. -/
def mean (v : Vector) : Float := v.sum / v.size.toFloat

/-- Within-stratum variance from leave-one-person-out estimates. -/
def jackknifeVariance (v : Vector) : Float :=
  let center := mean v
  let n := v.size.toFloat
  (v.map fun a => (a-center)*(a-center)).sum * (n-1)/n

def dot (a b : Vector) : Float := (a.zipWith (· * ·) b).sum

/-- Least squares for small dense designs. Scale columns by max norm,
    use two passes of modified Gram-Schmidt, then back-substitute in R.
    Reject numerically dependent columns instead of regularizing an
    unidentified contrast. The rank tolerance is relative to each column. -/
def leastSquares (xs : Array Vector) (y : Vector) : Option Vector := do
  let first ← xs[0]?
  let k := first.size
  guard (k > 0 && xs.size == y.size && y.size ≥ k && y.all Float.isFinite &&
    xs.all fun x => x.size == k && x.all Float.isFinite)
  let mut q : Array Vector := #[]
  let mut r : Array Vector := #[]
  let mut scales : Vector := #[]
  for j in [:k] do
    let col := xs.map (·[j]!)
    let scale ← (col.map Float.abs).max?
    guard (scale > 0)
    scales := scales.push scale
    let mut v := col.map (· / scale)
    let norm := (dot v v).sqrt
    let mut coeff := Array.replicate j (0.0 : Float)
    for _ in [:2] do
      for i in [:j] do
        let u := q[i]!
        let a := dot u v
        coeff := coeff.modify i (· + a)
        v := v.zipWith (fun b c => b-a*c) u
    let d := (dot v v).sqrt
    guard (d.isFinite && d > 1e-12 * norm)
    q := q.push (v.map (· / d))
    r := r.push (coeff.push d)
  let mut b := q.map (dot · y)
  for step in [:k] do
    let j := k-1-step
    let x := b[j]! / r[j]![j]!
    for i in [:j] do
      b := b.modify i (· - x*r[j]![i]!)
    b := b.set! j (x / scales[j]!)
  guard (b.all Float.isFinite)
  return b

end NutriForm.Statistics
