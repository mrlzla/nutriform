module
public import NutriForm.Validation.Artery

/-! Identification of a CT growth exponent on baseline and 12-month pairs.
    Calibration uses no observations from the external study. -/
@[expose] public section
namespace NutriForm.Validation.CalciumKinetics
open Artery (CT mean fitCT se)
open NutriForm.Insulin.Artery (deposit validNumbers)

structure Growth where
  power : Float
  rate : Float
  loss : Float
  deriving Inhabited, Repr

/-- Integrated dX/dt = k X^p. Choose immediate growth from zero for p < 1.
    The exponential branch preserves zero. -/
def forecast (p k t x : Float) : Float :=
  if p == 1 then x * Float.exp (k*t)
  else
    let q := 1-p
    Float.pow (Float.pow x q + q*k*t) (1/q)

/-- Candidate rates are the individual nonnegative one-year interpolation
    rates, plus zero. This discrete estimator need not minimize continuous loss. -/
def candidate (p : Float) (r : CT) : Float :=
  if r.finish ≤ r.start then 0
  else if p == 1 then
    if r.start == 0 then 0 else Float.log (r.finish/r.start)
  else
    let q := 1-p
    (Float.pow r.finish q - Float.pow r.start q) / q

def loss (rows : Array CT) (p k : Float) : Float := Id.run do
  let mut total := 0.0
  for r in rows do total := total + (forecast p k 1 r.start-r.finish).abs
  return total / Float.ofNat rows.size

def fitPower (rows : Array CT) (p : Float) : Option Growth := do
  guard (p ≥ 0 && p ≤ 1 && !rows.isEmpty && rows.all fun r => validNumbers [r.start,r.finish])
  -- Constant increments minimize absolute loss at any median. Choose the
  -- lower median directly, so accumulation order cannot break an exact tie.
  if p == 0 then
    let deltas := (rows.map fun r => r.finish-r.start).qsort (· < ·)
    let k := max 0 (← deltas[(rows.size-1)/2]?)
    let err := loss rows p k
    guard err.isFinite
    return ⟨p,k,err⟩
  let mut best := Growth.mk p 0 (loss rows p 0)
  for r in rows do
    let k := candidate p r
    if k > 0 && k.isFinite then
      let err := loss rows p k
      if err < best.loss || (err == best.loss && k < best.rate) then best := ⟨p,k,err⟩
  guard best.loss.isFinite
  return best

def profile (rows : Array CT) : Option (Array Growth) := do
  guard (rows.any (·.start > 0))
  (Array.range 21).mapM fun i => fitPower rows (Float.ofNat i / 20)

def bestFit (fits : Array Growth) : Option Growth := do
  let first ← fits[0]?
  return fits.foldl (fun b r => if r.loss < b.loss then r else b) first

structure Check where
  horizon : Float
  pairs : Array CT

/-- The same frozen training fit is used at every interval in the other study.
    Each interval is reported separately because participants may recur. -/
def transfer (label : String) (train : Array CT) (checks : List Check) :
    Option (List String) := do
  let legacy ← fitCT train
  let fits ← profile train
  let best ← bestFit fits
  let near := fits.filter (·.loss ≤ best.loss*1.05)
  let root ← fits[10]?
  let linear ← fits[20]?
  let mut out := [s!"{label} train={train.size} power={best.power} rate={best.rate} trainMAE={best.loss} within5pct={near.size}/21",
    "  profile p:MAE " ++ String.intercalate " " (fits.toList.map fun r => s!"{r.power}:{r.loss}")]
  for c in checks do
    guard (c.horizon > 0 && c.horizon.isFinite && c.pairs.size > 1 &&
      c.pairs.all fun r => validNumbers [r.start,r.finish])
    let pred := fun (g : Growth) (x : Float) => forecast g.power g.rate c.horizon x
    let errors := fun (f : Float → Float) => c.pairs.map fun r => (f r.start-r.finish).abs
    let old := errors fun x => deposit x legacy.mineralVelocity c.horizon
    let prop := errors fun x => x * Float.pow legacy.proportional c.horizon
    let newErrors := errors (pred best)
    let gain := old.zipWith (· - ·) newErrors
    let nearLoss := near.map fun g => mean (errors (pred g))
    let low := nearLoss.foldl min (mean newErrors)
    let high := nearLoss.foldl max (mean newErrors)
    out := out ++ [s!"  years={c.horizon} n={c.pairs.size} oldRoot={mean old} oldProp={mean prop} refitRoot={mean (errors (pred root))} refitProp={mean (errors (pred linear))} tuned={mean newErrors} gainSE={se gain} nearMAE={low}..{high}"]
  return out

end NutriForm.Validation.CalciumKinetics
