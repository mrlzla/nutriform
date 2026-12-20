module

/-! Shared floating-point routines. Numerical checks are in Tests.lean and
    the independent NumPy regressions. The solver interface checks shape and finiteness. Numerical accuracy
    and conditioning are assessed separately. -/
public section
namespace NutriForm.Statistics
abbrev Vector := Array Float

/-- Caller supplies a nonempty sample. -/
def mean (v : Vector) : Float := v.sum / v.size.toFloat

/-- Standard error of the mean of at least two independent units.
    The caller determines the unit (e.g. participant, not visit). -/
def seMean (v : Vector) : Float :=
  let center := mean v
  let n := v.size.toFloat
  ((v.map fun x => (x-center)*(x-center)).sum / (n*(n-1))).sqrt

/-- Within-stratum variance from leave-one-person-out estimates. -/
def jackknifeVariance (v : Vector) : Float :=
  let center := mean v
  let n := v.size.toFloat
  (v.map fun a => (a-center)*(a-center)).sum * (n-1)/n

def dot (a b : Vector) : Float := (a.zipWith (· * ·) b).sum

/-- Thin QR factors of a design whose columns were divided by their largest
    absolute entries. With `S = diag scales`, the design equals `Q R S`.
    `r[j]` stores column `j` of `R`, so `r[j][i]` is `R i j` for `i ≤ j`. -/
structure QR where
  q : Array Vector
  r : Array Vector
  scales : Vector

/-- Scale columns by max norm and use two passes of modified Gram-Schmidt.
    Reject numerically dependent columns instead of regularizing an
    unidentified contrast. The rank tolerance is relative to each column. -/
private def qrFactor (xs : Array Vector) (k : Nat) : Option QR := do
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
  return ⟨q, r, scales⟩

/-- Least-squares coefficients by back-substitution in `R`, then unscaling. -/
def QR.solve (f : QR) (y : Vector) : Vector := Id.run do
  let k := f.q.size
  let mut b := f.q.map (dot · y)
  for step in [:k] do
    let j := k-1-step
    let x := b[j]! / f.r[j]![j]!
    for i in [:j] do
      b := b.modify i (· - x*f.r[j]![i]!)
    b := b.set! j (x / f.scales[j]!)
  return b

/-- Least squares for small dense designs through the scaled QR factors. -/
private def qrCandidate (xs : Array Vector) (y : Vector) (k : Nat) : Option Vector :=
  (qrFactor xs k).map (·.solve y)

/-- Solve a positive definite Newton system by Cholesky factorization. -/
private def choleskyCandidate (matrix rhs : Vector) : Option Vector := do
  let n := rhs.size
  let mut l := matrix
  let mut x := rhs
  for i in [:n] do
    for j in [:i+1] do
      let mut v := l[i*n+j]!
      for k in [:j] do v := v - l[i*n+k]! * l[j*n+k]!
      if i == j then
        guard (v > 0 && v.isFinite)
        l := l.set! (i*n+j) v.sqrt
      else
        l := l.set! (i*n+j) (v / l[j*n+j]!)
    let mut v := x[i]!
    for j in [:i] do v := v - l[i*n+j]! * x[j]!
    x := x.set! i (v / l[i*n+i]!)
  for k in [:n] do
    let i := n-1-k
    let mut v := x[i]!
    for j in [i+1:n] do v := v - l[j*n+i]! * x[j]!
    x := x.set! i (v / l[i*n+i]!)
  return x

private def checked (n : Nat) (candidate : Option Vector) : Option Vector := do
  let b ← candidate
  guard (b.size == n && b.all Float.isFinite)
  return b

/-- Full dense design in row order. -/
def leastSquares (xs : Array Vector) (y : Vector) : Option Vector := do
  let k := (← xs[0]?).size
  guard (k > 0 && xs.size == y.size && y.size ≥ k && y.all Float.isFinite &&
    xs.all fun x => x.size == k && x.all Float.isFinite)
  checked k (qrCandidate xs y k)

/-- QR factors of a full dense design in row order, with one factor column per
    design column. Used where a test needs more than the coefficients. -/
def factor (xs : Array Vector) : Option QR := do
  let k := (← xs[0]?).size
  guard (k > 0 && xs.size ≥ k && xs.all fun x => x.size == k && x.all Float.isFinite)
  let f ← qrFactor xs k
  guard (f.q.size == k && f.r.size == k && f.scales.size == k)
  return f

/-- Lower triangle of a positive definite system in row-major storage. -/
def cholesky (matrix rhs : Vector) : Option Vector := do
  let n := rhs.size
  guard (n > 0 && matrix.size == n*n && rhs.all Float.isFinite && matrix.all Float.isFinite)
  checked n (choleskyCandidate matrix rhs)

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

private theorem checked_sound {k b v} (h : checked k v = some b) :
    b.size = k ∧ b.all Float.isFinite = true := by
  simp only [checked, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,_,_,hg,rfl⟩ := h
  simpa only [Bool.and_eq_true,beq_iff_eq] using guard_ok hg

theorem leastSquares_sound {xs y b} (h : leastSquares xs y = some b) :
    0 < b.size ∧ b.size ≤ y.size ∧ xs.size = y.size ∧
    (∀ x ∈ xs, x.size = b.size ∧ x.all Float.isFinite = true) ∧
    y.all Float.isFinite = true ∧ b.all Float.isFinite = true := by
  simp only [leastSquares, bind, Option.bind_eq_some_iff] at h
  obtain ⟨row,_,_,hg,hb⟩ := h
  have ⟨size,finite⟩ := checked_sound hb
  have valid := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at valid
  obtain ⟨⟨⟨⟨positive,eq⟩,le⟩,fy⟩,rows⟩ := valid
  refine ⟨by rwa [size],by rwa [size],eq,?_,fy,finite⟩
  intro x hx
  obtain ⟨i,hi,rfl⟩ := Array.mem_iff_getElem.mp hx
  rw [size]
  simpa only [Bool.and_eq_true, beq_iff_eq] using Array.all_eq_true.mp rows i hi

theorem cholesky_sound {matrix rhs b} (h : cholesky matrix rhs = some b) :
    0 < rhs.size ∧ matrix.size = rhs.size*rhs.size ∧
    b.size = rhs.size ∧ b.all Float.isFinite = true := by
  simp only [cholesky, bind, Option.bind_eq_some_iff] at h
  obtain ⟨_,hg,hb⟩ := h
  have valid := guard_ok hg
  simp only [Bool.and_eq_true,decide_eq_true_eq,beq_iff_eq] at valid
  exact ⟨valid.1.1.1,valid.1.1.2,checked_sound hb⟩

end NutriForm.Statistics
