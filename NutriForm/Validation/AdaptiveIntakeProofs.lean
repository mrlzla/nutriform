module
public import NutriForm.Validation.AdaptiveIntake
public import NutriForm.Validation.RegressionProofs
public import Mathlib.Analysis.Real.Sqrt
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Positivity

public section
namespace NutriForm.Validation.AdaptiveIntake

/-- Combining the two period denominators gives the same exact latent person
variance and mean as the separate precision terms used in the Float predictor. -/
theorem combined_posterior (person da db na nb a b : Rat)
    (hp : 0 ≤ person) (hda : 0 < da) (hdb : 0 < db) (ha : 0 ≤ na) (hb : 0 ≤ nb) :
    let combined := da * db + person * (na * db + nb * da)
    let personVar := person / (1 + person * (na / da + nb / db))
    person * da * db / combined = personVar ∧
      person * (a * db + b * da) / combined = personVar * (a / da + b / db) := by
  dsimp only
  have hc : 0 < da * db + person * (na * db + nb * da) := by positivity
  have hd : 0 < 1 + person * (na / da + nb / db) := by positivity
  constructor <;> field_simp [ne_of_gt hda, ne_of_gt hdb, ne_of_gt hc, ne_of_gt hd]

/-- The reported numerical errors are in kcal for both the posterior center and
predictive standard deviation. The exact reference conditions on the fitted
variance components and the stored history summaries. -/
def posteriorAccurate (v : Variance) (history : History) (day : Nat) (frozen : Float)
    (result : Prediction) (c : PosteriorCertificate) : Prop :=
  ∃ (center sd referenceCenter referenceVariance : Rat),
    posteriorReference v history day frozen = some (referenceCenter, referenceVariance) ∧
    Sensitivity.binary64 result.center = some center ∧ Sensitivity.binary64 result.sd = some sd ∧
    0 ≤ (referenceVariance : ℝ) ∧
    |(center : ℝ) - (referenceCenter : ℝ)| ≤ (c.centerUnits : ℝ)/1000000000000000000 ∧
    |(sd : ℝ) - Real.sqrt (referenceVariance : ℝ)| ≤ (c.sdUnits : ℝ)/1000000000000000000 ∧
    (c.centerUnits : ℝ)/1000000000000000000 ≤ 1/100000000 ∧
    (c.sdUnits : ℝ)/1000000000000000000 ≤ 1/100000000

private theorem enclosure_sound {m s target variance : Rat} {c : PosteriorCertificate}
    (h : posteriorEnclosed m s target variance c) :
    0 ≤ (variance : ℝ) ∧
    |(m : ℝ) - (target : ℝ)| ≤ (c.centerUnits : ℝ)/1000000000000000000 ∧
    |(s : ℝ) - Real.sqrt (variance : ℝ)| ≤ (c.sdUnits : ℝ)/1000000000000000000 ∧
    (c.centerUnits : ℝ)/1000000000000000000 ≤ 1/100000000 ∧
    (c.sdUnits : ℝ)/1000000000000000000 ≤ 1/100000000 := by
  obtain ⟨hv, hs, hml, hmu, hmt, hsv, hvs, hst⟩ := h
  let cb : ℝ := (Regression.bound c.centerUnits : ℝ)
  let sb : ℝ := (Regression.bound c.sdUnits : ℝ)
  have vn : 0 ≤ (variance : ℝ) := by exact_mod_cast hv
  have sp : 0 < (s : ℝ) := by exact_mod_cast hs
  have sbn : 0 ≤ sb := by unfold sb Regression.bound; positivity
  have centerLower : -cb ≤ (m : ℝ) - (target : ℝ) := by
    unfold cb
    exact_mod_cast hml
  have centerUpper : (m : ℝ) - (target : ℝ) ≤ cb := by
    unfold cb
    exact_mod_cast hmu
  have centerTol : cb ≤ (Regression.tolerance : ℝ) := by
    unfold cb
    exact_mod_cast hmt
  have sdTol : sb ≤ (Regression.tolerance : ℝ) := by
    unfold sb
    exact_mod_cast hst
  have varianceUpper : (variance : ℝ) ≤ ((s : ℝ) + sb)^2 := by
    unfold sb
    exact_mod_cast hvs
  have sdUpper : Real.sqrt (variance : ℝ) ≤ (s : ℝ) + sb := by
    simpa only [Real.sqrt_sq (add_nonneg sp.le sbn)] using Real.sqrt_le_sqrt varianceUpper
  have sdLower : (s : ℝ) - sb ≤ Real.sqrt (variance : ℝ) := by
    by_cases nonneg : 0 ≤ (s : ℝ) - sb
    · have hnot : ¬ s < Regression.bound c.sdUnits := by
        have hle : sb ≤ (s : ℝ) := by linarith
        unfold sb at hle
        exact not_lt_of_ge (by exact_mod_cast hle)
      have varianceLower : ((s : ℝ) - sb)^2 ≤ (variance : ℝ) := by
        unfold sb
        exact_mod_cast hsv.resolve_left hnot
      simpa only [Real.sqrt_sq nonneg] using Real.sqrt_le_sqrt varianceLower
    · exact le_trans (le_of_not_ge nonneg) (Real.sqrt_nonneg _)
  have centerError : |(m : ℝ) - (target : ℝ)| ≤ cb := abs_le.mpr ⟨centerLower, centerUpper⟩
  have sdError : |(s : ℝ) - Real.sqrt (variance : ℝ)| ≤ sb := abs_le.mpr ⟨by linarith, by linarith⟩
  simp only [cb, sb, Regression.bound, Regression.tolerance] at centerError sdError centerTol sdTol
  push_cast at centerError sdError centerTol sdTol
  exact ⟨vn, centerError, sdError, centerTol, sdTol⟩

theorem certifyPrediction_sound {v : Variance} {history : History} {day : Nat} {frozen : Float}
    {result : Prediction} {c : PosteriorCertificate}
    (h : certifyPrediction v history day frozen result = some c) :
    posteriorAccurate v history day frozen result c := by
  simp only [certifyPrediction, bind, Option.bind_eq_some_iff, pure, Option.some.injEq,
    Prod.exists] at h
  obtain ⟨m, variance, href, center, hm, sd, hs, _, enclosed, rfl⟩ := h
  exact ⟨center, sd, m, variance, href, hm, hs, enclosure_sound (Regression.passed enclosed)⟩

theorem certifiedPredict_sound {v : Variance} {history : History} {day : Nat} {frozen : Float}
    {result : CertifiedPrediction} (h : certifiedPredict v history day frozen = some result) :
    result.prediction = predict v history day frozen ∧
    posteriorAccurate v history day frozen result.prediction result.certificate := by
  simp only [certifiedPredict, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_, checked, rfl⟩ := h
  exact ⟨rfl, certifyPrediction_sound checked⟩

end NutriForm.Validation.AdaptiveIntake
