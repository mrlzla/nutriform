module
public import NutriForm.Validation.FiberKinetics
public import NutriForm.Insulin.MatrixProofs
import Mathlib.Tactic.Linarith
import Mathlib.Algebra.Order.BigOperators.Group.List

public section
namespace NutriForm.Insulin.FiberKinetics

theorem absorbWith_conserves (params : KineticParameters) (grams : Rat) :
    (absorbWith params grams).bins.sum + (absorbWith params grams).residual = max 0 grams := by
  unfold absorbWith
  rw [Matrix.run_conserves]
  simp [Matrix.Compartments.total]

theorem absorbWith_nonnegative (params : KineticParameters) (grams : Rat) :
    (∀ g ∈ (absorbWith params grams).bins, 0 ≤ g) ∧
    0 ≤ (absorbWith params grams).remaining.stomach ∧
    0 ≤ (absorbWith params grams).remaining.intestine := by
  unfold absorbWith
  exact Matrix.run_nonnegative _ _ (le_max_left ..) (show (0 : Rat) ≤ 0 from le_rfl)

theorem absorbWith_length (params : KineticParameters) (grams : Rat) :
    (absorbWith params grams).bins.length = 4 := by
  simp [absorbWith, Matrix.run_length]

theorem fastFraction_bounds (s : Settings) (p : Integration.Product) :
    0 ≤ (food s p).fastFraction ∧ (food s p).fastFraction ≤ 1 := by
  obtain ⟨hb, hs, hi⟩ := absorbWith_nonnegative (settingsFor p.processing s) 1
  have ht := absorbWith_conserves (settingsFor p.processing s) 1
  have hsum : 0 ≤ (absorb s p.processing 1).bins.sum := List.sum_nonneg hb
  refine ⟨hsum, ?_⟩
  have hres : 0 ≤ (absorbWith (settingsFor p.processing s) 1).residual := add_nonneg hs hi
  change (absorbWith (settingsFor p.processing s) 1).bins.sum ≤ 1
  rw [max_eq_right (by decide : (0 : Rat) ≤ 1)] at ht
  linarith

example : halfTimeSquared oatLowHalfTime (viscosityIndex oatLowViscosity) = oatLowHalfTime^2 ∧
    halfTimeSquared oatLowHalfTime (viscosityIndex oatHighViscosity) = oatHighHalfTime^2 := by
  decide +kernel

open NutriForm.Validation.FiberKinetics in
example :
    predict { gastricShare := 0 } .peak Matrix.trainPomace = Matrix.trainPomace.observed ∧
    predict {} .peak Matrix.trainPomace = Matrix.trainPomace.observed ∧
    predict { gastricShare := 1 } .peak Matrix.trainPomace = Matrix.trainPomace.observed := by
  decide +kernel

example :
    (absorb { gastricShare := 0 } Matrix.pomaceOrangeJuice 25).remaining.stomach <
      (absorb { gastricShare := 1 } Matrix.pomaceOrangeJuice 25).remaining.stomach ∧
    (absorb { gastricShare := 1 } Matrix.pomaceOrangeJuice 25).remaining.intestine <
      (absorb { gastricShare := 0 } Matrix.pomaceOrangeJuice 25).remaining.intestine := by
  decide +kernel

end NutriForm.Insulin.FiberKinetics
