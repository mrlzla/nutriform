module
public import NutriForm.Validation.ChallengeCheck
public import Mathlib.Basic.Real.Basic
import Mathlib.Tactic.LinearCombination
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity

public section
namespace NutriForm.Validation.ChallengeNNLS

@[expose] def realRow (r : Row Rat) : Row ℝ := ⟨r.level, r.rate, r.observed⟩

@[expose] def realGains (c : Gains Rat) : Gains ℝ := ⟨c.level, c.rate⟩

private def realMoments (s : Moments Rat) : Moments ℝ := ⟨s.ll, s.lr, s.rr, s.ly, s.ry⟩

/-- The real sum of squared residuals formed from the decoded design and response. -/
@[expose] noncomputable def loss (rows : List (Row ℝ)) (c : Gains ℝ) : ℝ :=
  (rows.map fun r => (r.level * c.level + r.rate * c.rate - r.observed)^2).sum

private theorem moments_cast (rows : List (Row Rat)) :
    moments (rows.map realRow) = realMoments (moments rows) := by
  induction rows with
  | nil => simp [moments, realMoments]
  | cons r rs ih =>
    rw [List.map_cons, moments, ih, moments]
    simp [realMoments, realRow]

private theorem levelGradient_cast (s : Moments Rat) (c : Gains Rat) :
    levelGradient (realMoments s) (realGains c) = ((levelGradient s c : Rat) : ℝ) := by
  simp [levelGradient, realMoments, realGains]

private theorem rateGradient_cast (s : Moments Rat) (c : Gains Rat) :
    rateGradient (realMoments s) (realGains c) = ((rateGradient s c : Rat) : ℝ) := by
  simp [rateGradient, realMoments, realGains]

private theorem loss_nonneg (rows : List (Row ℝ)) (c : Gains ℝ) : 0 ≤ loss rows c := by
  induction rows with
  | nil => simp [loss]
  | cons r rs ih =>
    exact add_nonneg (sq_nonneg _) ih

private theorem loss_gap (rows : List (Row ℝ)) (a c : Gains ℝ) :
    loss rows a - loss rows c =
      loss (rows.map fun r => ⟨r.level, r.rate, 0⟩) ⟨a.level - c.level, a.rate - c.rate⟩ +
      2 * (levelGradient (moments rows) c * (a.level - c.level) +
        rateGradient (moments rows) c * (a.rate - c.rate)) := by
  induction rows with
  | nil => simp [loss, moments, levelGradient, rateGradient]
  | cons r rs ih =>
    simp only [loss, List.map_cons, List.sum_cons, moments, levelGradient, rateGradient,
      sub_zero] at *
    linear_combination ih

/-- A feasible real competitor cannot improve on an exact KKT witness. -/
theorem kkt_optimal (rows : List (Row Rat)) (witness : Gains Rat)
    (h : kkt (moments rows) witness) (a : Gains ℝ) (hl : 0 ≤ a.level) (hr : 0 ≤ a.rate) :
    loss (rows.map realRow) (realGains witness) ≤ loss (rows.map realRow) a := by
  rcases h with ⟨_, _, hgl, hgr, hcl, hcr⟩
  let l := levelGradient (moments (rows.map realRow)) (realGains witness)
  let r := rateGradient (moments (rows.map realRow)) (realGains witness)
  have hl' : 0 ≤ l := by
    dsimp [l]
    rw [moments_cast, levelGradient_cast]
    exact_mod_cast hgl
  have hr' : 0 ≤ r := by
    dsimp [r]
    rw [moments_cast, rateGradient_cast]
    exact_mod_cast hgr
  have hcl' : l * (realGains witness).level = 0 := by
    dsimp [l]
    rw [moments_cast, levelGradient_cast, mul_comm]
    change (witness.level : ℝ) * _ = 0
    exact_mod_cast hcl
  have hcr' : r * (realGains witness).rate = 0 := by
    dsimp [r]
    rw [moments_cast, rateGradient_cast, mul_comm]
    change (witness.rate : ℝ) * _ = 0
    exact_mod_cast hcr
  have hgap := loss_gap (rows.map realRow) a (realGains witness)
  change _ = _ + 2 * (l * (a.level - _) + r * (a.rate - _)) at hgap
  simp only [mul_sub, hcl', hcr', sub_zero] at hgap
  have hnn := loss_nonneg ((rows.map realRow).map fun x => ⟨x.level, x.rate, 0⟩)
    ⟨a.level - (realGains witness).level, a.rate - (realGains witness).rate⟩
  linarith [mul_nonneg hl' hl, mul_nonneg hr' hr]

/-- Successful exact certification checks both KKT and coefficient error. -/
theorem certify_sound {rows : List (Row Rat)} {candidate witness : Gains Rat}
    (h : certify rows candidate = some witness) :
    kkt (moments rows) witness ∧ close candidate witness := by
  simp only [certify, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨w, _, u, hg, rfl⟩ := h
  by_contra hn
  simp [guard, hn] at hg

private theorem within_cast {a b : Rat} (h : within a b) :
    |(a : ℝ) - (b : ℝ)| ≤ (1 : ℝ) / 100000000 := by
  obtain ⟨hl, hr⟩ := h
  have hl' : ((-Regression.tolerance : Rat) : ℝ) ≤ ((a - b : Rat) : ℝ) := by
    exact_mod_cast hl
  have hr' : ((a - b : Rat) : ℝ) ≤ (Regression.tolerance : ℝ) := by
    exact_mod_cast hr
  exact abs_le.mpr ⟨by simpa [Regression.tolerance] using hl',
    by simpa [Regression.tolerance] using hr'⟩

/-- The returned witness is a real nonnegative optimum and each decoded
numerical coefficient is within 1e-8 of its corresponding exact coefficient. -/
theorem verify_sound {rows : List (Row Float)} {candidate : Gains Float} {witness : Gains Rat}
    (h : verify rows candidate = some witness) :
    ∃ (rs : List (Row Rat)) (c : Gains Rat),
      rows.mapM decodeRow = some rs ∧ decodeGains candidate = some c ∧
      0 ≤ (realGains witness).level ∧ 0 ≤ (realGains witness).rate ∧
      (∀ a : Gains ℝ, 0 ≤ a.level → 0 ≤ a.rate →
        loss (rs.map realRow) (realGains witness) ≤ loss (rs.map realRow) a) ∧
      |(realGains c).level - (realGains witness).level| ≤ (1 : ℝ) / 100000000 ∧
      |(realGains c).rate - (realGains witness).rate| ≤ (1 : ℝ) / 100000000 := by
  simp only [verify, bind, Option.bind_eq_some_iff] at h
  obtain ⟨rs, hrs, c, hc, hcheck⟩ := h
  have ⟨hk, hl, hr⟩ := certify_sound hcheck
  refine ⟨rs, c, hrs, hc, ?_, ?_, kkt_optimal rs witness hk, ?_, ?_⟩
  · change 0 ≤ (witness.level : ℝ)
    exact_mod_cast hk.1
  · change 0 ≤ (witness.rate : ℝ)
    exact_mod_cast hk.2.1
  · exact within_cast hl
  · exact within_cast hr

end NutriForm.Validation.ChallengeNNLS
