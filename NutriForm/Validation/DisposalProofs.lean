module
public import NutriForm.Validation.TracerIR
public import NutriForm.Validation.ChallengeProofs
import Mathlib.Data.Rat.BigOperators
import Mathlib.Tactic.NormNum

public section
namespace NutriForm.Validation.Disposal
open ChallengeNNLS

private theorem objective_cast (rows : List (Row Rat)) (b : Gains Rat) :
    (objective rows b : ℝ) = loss (rows.map realRow) (realGains b) := by
  induction rows with
  | nil => simp [objective,loss]
  | cons r rs ih =>
    unfold objective loss at *
    simp only [List.map_cons, List.sum_cons, Rat.cast_add, sq, Rat.cast_sub,
      Rat.cast_mul, realGains, realRow] at ih ⊢
    rw [ih]

private theorem dominates_sound {day v k} (h : dominates day v k = true)
    (a : Gains ℝ) (hl : 0 ≤ a.level) (hr : 0 ≤ a.rate) :
    (v : ℝ) ≤ loss ((design day k).map realRow) a := by
  unfold dominates at h
  split at h
  · contradiction
  · rename_i best hb
    simp only [slice,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at hb
    obtain ⟨b,hb,rfl⟩ := hb
    have hk : kkt (moments (design day k)) b :=
      of_decide_eq_true (List.find?_some (p := fun c => decide (kkt (moments (design day k)) c)) hb)
    have hle : (v : ℝ) ≤ (objective (design day k) b : ℝ) := by
      have hv : v ≤ objective (design day k) b := of_decide_eq_true h
      exact Rat.cast_le.mpr hv
    rw [objective_cast] at hle
    exact hle.trans (kkt_optimal _ _ hk a hl hr)

/-- Compare against every dose on the grid and every pair of nonnegative
    real gains. No assumption of an interior optimum or unique dose is needed. -/
theorem verify_sound {day ks k basal reserve opt}
    (h : verify day ks k basal reserve = some opt) :
    ∃ dose b, Sensitivity.binary64 k = some dose ∧
      (∃ j ∈ ks, (j : Rat) = dose) ∧ decodeGains ⟨basal,reserve⟩ = some b ∧
      close b opt ∧ 0 ≤ opt.level ∧ 0 ≤ opt.rate ∧
      ∀ j ∈ ks, ∀ a : Gains ℝ, 0 ≤ a.level → 0 ≤ a.rate →
        loss ((design day dose).map realRow) (realGains opt) ≤
          loss ((design day j).map realRow) a := by
  simp only [verify,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨dose,hd,_,hm,b,hb,_,hc,_,ha,rfl⟩ := h
  have ⟨hk,he⟩ := certify_sound hc
  simp [guard] at hm ha
  refine ⟨dose,b,hd,hm,hb,he,hk.1,hk.2.1,?_⟩
  intro j hj a hl hr
  rw [← objective_cast]
  exact dominates_sound (ha j hj) a hl hr

end NutriForm.Validation.Disposal

namespace NutriForm.Validation.TracerIR

/-- Both comparisons use the same day-only data and fully checked grids. -/
theorem certifiedProfiles_sound {day fixed best}
    (h : certifiedProfiles day = some (fixed,best)) :
    fixed = conditional day 330 ∧ best = profile day ∧
    ∃ rows ref opt, Disposal.decode day.level day.rd = some rows ∧
      Disposal.verify rows [330] fixed.k fixed.basal fixed.reserve = some ref ∧
      Disposal.verify rows Disposal.grid best.k best.basal best.reserve = some opt := by
  simp only [certifiedProfiles,bind,Option.bind_eq_some_iff,pure,Option.some.injEq,Prod.mk.injEq] at h
  obtain ⟨rows,hr,ref,hf,opt,hb,rfl,rfl⟩ := h
  exact ⟨rfl,rfl,rows,ref,opt,hr,hf,hb⟩

end NutriForm.Validation.TracerIR
