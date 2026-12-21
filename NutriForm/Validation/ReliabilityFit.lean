module

/-! Robust calibration of small sets of effects centered at a null of zero. The caller
supplies effects in a common unit, such as log ratios or raw differences. The external
scenario scale sets the prior width and nominal observation spread in that unit.
The original fit uses a shared scale. The expanded fit can add sampling variance to each component.

The common effect has prior `θ ∼ N(0, scale²)`. Given `θ`, each reported effect comes
independently from `N(θ, scale²)` or `N(θ, (k * scale)²)`, with prior wide-component
probability `epsilon`. We sum over the latent assignments and integrate out `θ`.
-/
public section
namespace NutriForm.Validation.ReliabilityFit

structure Result where
  /-- Posterior mean of the common effect. -/
  estimate : Float
  /-- Posterior probabilities of wide-component membership in input order. -/
  wide : List Float
  /-- Posterior standard deviation of the common effect. -/
  sd : Float
  deriving Repr

private def assignments : Nat → List (List Bool)
  | 0 => [[]]
  | n + 1 => (assignments n).flatMap fun rest => [false :: rest, true :: rest]

private structure Component where
  wide : List Bool
  logWeight : Float
  mean : Float
  sd : Float

/-- Write `rᵢ` for the inverse scale multiplier and `A = 1 + ∑ rᵢ²`.
Conditional on the assignment, `m = ∑ rᵢ² yᵢ / A` and the posterior variance is
`scale² / A`. The log marginal likelihood, up to a shared constant, is
`∑ log(rᵢ) - log(A)/2 - (m² + ∑ rᵢ²(yᵢ - m)²)/(2 scale²)`.
The centered quadratic avoids cancellation between large sums of squares. -/
private def component (ys : List Float) (scale epsilon k : Float) (wide : List Bool) (ses : List Float) :
    Component :=
  let inverse := List.zipWith (fun (flag : Bool) (se : Float) =>
    let width := if flag then k else 1
    let extra := se / scale
    if se == 0 then 1 / width else 1 / (width*width + extra*extra).sqrt) wide ses
  let precisions := inverse.map fun r => r * r
  let precision := 1 + precisions.sum
  let mean := (List.zipWith (fun y r => (r * y) * (r / precision)) ys inverse).sum
  let priorAndScale := (List.zipWith (fun (flag : Bool) (r : Float) =>
    (if flag then epsilon.log else (1-epsilon).log) + r.log) wide inverse).sum
  let residuals := List.zipWith (fun y r =>
    let residual := (r * y - r * mean) / scale
    residual * residual) ys inverse
  let standardizedMean := mean / scale
  let quadratic := standardizedMean * standardizedMean + residuals.sum
  ⟨wide, priorAndScale - 0.5 * (precision.log + quadratic), mean, scale / precision.sqrt⟩

/-- Fit in the supplied effect unit. `epsilon` must be in `[0, 1]`, `k ≥ 1`,
and `scale > 0`. Returns `none` on invalid input or if the largest log weight is nonfinite. -/
def fitWithSE (ys ses : List Float) (scale epsilon : Float) (k : Float := 5) : Option Result := do
  let n := ys.length
  guard (1 ≤ n && n ≤ 10 && ys.all Float.isFinite && ses.length == n &&
    ses.all (fun e => e.isFinite && e ≥ 0))
  guard (scale.isFinite && scale > 0 && epsilon.isFinite && 0 ≤ epsilon && epsilon ≤ 1 &&
    k.isFinite && k ≥ 1)
  if (epsilon == 0 || k == 1) && ses.all (· == 0) then
    let precision := 1 + Float.ofNat n
    let total := ys.sum
    let mean := if total.isFinite then total / precision else (ys.map (· / precision)).sum
    return ⟨mean, List.replicate n epsilon, scale / precision.sqrt⟩
  if epsilon == 1 || epsilon == 0 then
    let c := component ys scale epsilon k (List.replicate n (epsilon == 1)) ses
    guard (c.mean.isFinite && c.sd.isFinite)
    return ⟨c.mean, List.replicate n epsilon, c.sd⟩
  let components := (assignments n).map fun mask => component ys scale epsilon k mask ses
  let first ← components.head?
  let peak := components.foldl (fun best c => max best c.logWeight) first.logWeight
  guard peak.isFinite
  let shifted := components.map fun c => (c, (c.logWeight - peak).exp)
  let normalizer := (shifted.map Prod.snd).sum
  let estimate := (shifted.map fun (c, w) => (w / normalizer) * c.mean).sum
  let wide := (List.range n).map fun i =>
    let weights := shifted.map fun (c, w) => if c.wide[i]?.getD false then w else 0
    weights.sum / normalizer
  -- E[Var(θ | assignment, y)] + Var(E[θ | assignment, y]).
  let deviations := shifted.flatMap fun (c, w) =>
    let rootWeight := (w / normalizer).sqrt
    let difference := c.mean - estimate
    let between := if difference.isFinite then rootWeight * difference
      else rootWeight * c.mean - rootWeight * estimate
    [rootWeight * c.sd, between]
  let bound := deviations.foldl (fun b d => max b d.abs) 0
  let sd := if bound == 0 then 0 else
    let squares := deviations.map fun d =>
      let z := d / bound
      z * z
    bound * squares.sum.sqrt
  guard (estimate.isFinite && sd.isFinite)
  return ⟨estimate, wide, sd⟩

/-- Preserve the original four-observation interface and prior. -/
def fit (ys : List Float) (scale epsilon : Float) (k : Float := 5) : Option Result := do
  guard (ys.length ≤ 4)
  fitWithSE ys (List.replicate ys.length 0) scale epsilon k

/-- The Gaussian baseline, no-inflation case and isolated-outlier behavior. -/
def smoke : Bool := Id.run do
  let some base := fit [1, 2, 9] 1 0 | return false
  let some same := fit [1, 2, 9] 1 0.2 1 | return false
  let some robust := fit [0, 0, 9] 1 0.1 | return false
  let some reversed := fit [9, 0, 0] 1 0.1 | return false
  let some allWide := fit [2] 1 1 2 | return false
  let near : Float → Float → Bool := fun a b => (a - b).abs < 1e-12
  return near base.estimate 3 && near base.sd 0.5 && base.wide == [0, 0, 0] &&
    near same.estimate base.estimate && near same.sd base.sd &&
    same.wide.length == 3 && same.wide.all (near 0.2) &&
    robust.estimate > 0 && robust.estimate < 1 && robust.sd > base.sd &&
    robust.wide.length == 3 && robust.wide[2]?.getD 0 > 0.99 &&
    robust.wide[0]?.getD 1 < 0.1 && robust.wide[1]?.getD 1 < 0.1 &&
    near reversed.estimate robust.estimate && near reversed.sd robust.sd &&
    (List.zipWith near reversed.wide robust.wide.reverse).all id &&
    near allWide.estimate 0.4 && near allWide.sd (1 / (1.25 : Float).sqrt) &&
    allWide.wide == [1] && (fit [] 1 0.1).isNone && (fit [0] 0 0.1).isNone &&
    (fit [0] 1 (-0.1)).isNone && (fit [0] 1 0.1 0.5).isNone &&
    (fit [0, 0, 0, 0, 0] 1 0.1).isNone

end NutriForm.Validation.ReliabilityFit
