module
public import NutriForm.Insulin.ApoB
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.Arterial

/-- Hypothetical retained material after one equal-length period. Entry is a
    coefficient per unit exposure, removal is a fraction of the starting stock.
    No coefficient here is a clinical estimate. -/
def stock (start exposure entry removal : Rat) : Rat :=
  (1-removal)*start + entry*exposure

theorem stock_nonnegative {s a k r : Rat} (hs : 0 ≤ s) (ha : 0 ≤ a)
    (hk : 0 ≤ k) (hr : r ≤ 1) : 0 ≤ stock s a k r :=
  add_nonneg (mul_nonneg (sub_nonneg.mpr hr) hs) (mul_nonneg hk ha)

/-- For one measured transition, different feasible entry and removal rates
    can yield exactly the same observation. -/
theorem indistinguishable (s a k r t : Rat) :
    stock s a (k+t*s) (r+t*a) = stock s a k r := by
  unfold stock
  ring

theorem feasible_example :
    stock 10 100 (1/50) (1/10) = 11 ∧ stock 10 100 (1/25) (3/10) = 11 := by
  decide +kernel

/-- Equal cumulative exposure in opposite orders need not imply equal stock.
    The second year has the larger exposure on the left. -/
theorem timing (s a b k r : Rat) :
    stock (stock s a k r) b k r - stock (stock s b k r) a k r = k*r*(b-a) := by
  unfold stock
  ring

theorem later_higher {s a b k r : Rat} (h : a < b) (hk : 0 < k) (hr : 0 < r) :
    stock (stock s b k r) a k r < stock (stock s a k r) b k r := by
  apply sub_pos.mp
  rw [timing]
  exact mul_pos (mul_pos hk hr) (sub_pos.mpr h)

end NutriForm.Validation.Arterial
