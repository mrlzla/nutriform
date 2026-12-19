module
public import NutriForm.Validation.Uncertainty
public import NutriForm.Validation.Jackknife
public import NutriForm.Validation.KineticTransfer
public import NutriForm.Insulin.IntegrationProofs
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Validation.Calibration

open GlucoseSamples DoseResponse in
theorem glucose_samples :
    Jackknife.anchors leanCohort = [leanWater,lean10,lean25,lean75] ∧
    Jackknife.anchors obeseCohort = (-5/4 :: obeseGlucoseTransfer.map Prod.snd) := by
  decide +kernel

theorem paired_variance_decomposition (a : PairedArm) (r : Rat) :
    a.variance r = (a.beforeSE-a.afterSE)^2 + 2*(1-r)*a.beforeSE*a.afterSE := by
  unfold PairedArm.variance
  ring

theorem paired_variance_nonneg (a : PairedArm) (r : Rat) (h : r ≤ 1)
    (hb : 0 ≤ a.beforeSE) (ha : 0 ≤ a.afterSE) : 0 ≤ a.variance r := by
  rw [paired_variance_decomposition]
  exact add_nonneg (sq_nonneg _) (mul_nonneg (mul_nonneg
    (mul_nonneg (by decide) (sub_nonneg.mpr h)) hb) ha)

theorem acute_variance_nonneg (xs : List Rat) (r : Rat) (h : 0 ≤ r) (hr : r ≤ 1) :
    0 ≤ Acute.variance xs r := by
  have hs : 0 ≤ (xs.map (· ^ 2)).sum := by
    induction xs with
    | nil => simp
    | cons x rest ih =>
      rw [List.map_cons, List.sum_cons]
      exact add_nonneg (sq_nonneg _) ih
  exact div_nonneg (add_nonneg (mul_nonneg (sub_nonneg.mpr hr) hs)
    (mul_nonneg h (sq_nonneg _))) (by decide +kernel)

theorem saturation_fit : Acute.halfDose HFCSInteraction.yau = some 57 ∧
    (Acute.fitYau (.separate 57) false).map
      (fun f => Acute.doses.map fun x => Interactions.dot f.coeff (Shape.design (.separate 57) x)) =
    some Acute.responses := by decide +kernel

theorem timing_blind (s : Shape) (b : List Rat) :
    let predictions := Uncertainty.german.map fun x => Interactions.dot b (s.design x.dose)
    predictions[0]? = predictions[1]? := by rfl

theorem timing_error_floor (x : Rat) :
    96/100 ≤ |x - 7/100| + |x - (-89/100)| := by
  have h₁ : -(x - 7/100) ≤ |x - 7/100| := neg_le_abs _
  have h₂ : x - (-89/100) ≤ |x - (-89/100)| := le_abs_self _
  linarith

end NutriForm.Validation.Calibration
