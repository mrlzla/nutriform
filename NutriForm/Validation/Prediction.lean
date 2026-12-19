module
public import Std

/-! Prediction intervals in native nonnegative outcome units. Split membership
    depends on the row count and seed only. No shuffling by observed value. -/
@[expose] public section
namespace NutriForm.Validation.Prediction

structure Band where
  lower : Float
  upper : Float
  deriving Inhabited, Repr

def Band.valid (b : Band) : Bool :=
  b.lower.isFinite && b.upper.isFinite && 0 ≤ b.lower && b.lower ≤ b.upper

def Band.miss (b : Band) (y : Float) : Float := max 0 (max (b.lower-y) (y-b.upper))

def Band.expand (b : Band) (radius : Float) : Band :=
  ⟨max 0 (b.lower-radius), b.upper+radius⟩

/-- Two-sided central interval score. Alpha is 1/10. -/
def Band.score90 (b : Band) (y : Float) : Float :=
  b.upper-b.lower+20*b.miss y

/-- Exact, one-based ceil(0.9*(m+1)). No truncation to the sample maximum
    if a finite 90% cutoff cannot be obtained. -/
def rank90 (m : Nat) := (9*(m+1)+9)/10

def cutoff90 (scores : Array Float) : Option Float := do
  guard (scores.all fun s => s.isFinite && 0 ≤ s)
  (scores.qsort (· < ·))[rank90 scores.size - 1]?

/-- A deterministic Fisher-Yates permutation of indices. The driver uses
    this once per cohort and split, for every outcome and every model.
    The Park-Miller state is for resampling only. -/
def partition (n seed : Nat) : Option (Array Nat × Array Nat) := do
  guard (n ≥ 27 && seed > 0 && seed < 2147483647)
  let mut order := Array.range n
  let mut state := seed
  for k in [:n-1] do
    let i := n-1-k
    state := state*48271 % 2147483647
    let j := state % (i+1)
    order := order.swapIfInBounds i j
  let m := n / 3
  return (order.extract m n,order.extract 0 m)

structure Score where
  below : Nat
  above : Nat
  coverage : Float
  width : Float
  intervalScore : Float
  deriving Repr, Inhabited

def evaluate90 (bands : Array Band) (outcomes : Array Float) : Option Score := do
  let n := bands.size
  guard (n > 0 && n == outcomes.size && bands.all Band.valid &&
    outcomes.all fun y => 0 ≤ y && y.isFinite)
  let mut below := 0
  let mut above := 0
  let mut width := 0.0
  let mut loss := 0.0
  for h : i in [:bands.size] do
    let b := bands[i]
    let y := outcomes[i]!
    if y < b.lower then below := below+1
    if y > b.upper then above := above+1
    width := width + (b.upper-b.lower)
    loss := loss + b.score90 y
  guard (width.isFinite && loss.isFinite)
  let count := Float.ofNat n
  return ⟨below,above,Float.ofNat (n-below-above)/count,width/count,loss/count⟩

end NutriForm.Validation.Prediction
