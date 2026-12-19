module
public import NutriForm.Validation.Adipose
public import NutriForm.Insulin.DynamicsProofs
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Adipose

theorem redirect_balance (s : Dynamics.State) (energy toLiver : Rat) :
    (redirect s energy toLiver).total = s.total := by
  simp only [redirect,Dynamics.State.total,Feeding.Pools.total]
  ring

theorem step_balance {p : Dynamics.Settings} {k : Settings} {s : State}
    {u : Dynamics.Input} {f : Frame} (h : step p k s u = some f) :
    f.state.body.total = s.body.total + u.net := by
  unfold step at h
  simp only [Option.bind_eq_bind,Option.bind_eq_some_iff] at h
  obtain ⟨_,_,r,hr,_,_,he⟩ := h
  injection he with e
  subst f
  exact (redirect_balance ..).trans (Dynamics.step_balance hr).2.1

theorem calibrated_shares (o : Oil) :
    0 < visceralShare o ∧ visceralShare o < 1 ∧
    visceralShare o * (anchor o).totalL = (anchor o).visceralL := by
  cases o <;> decide +kernel

theorem clamp_anchors :
    clampReleaseRatio (76/100) = some (231/208) ∧
    clampReleaseRatio (21/100) = some (214/259) := by decide +kernel

end NutriForm.Insulin.Adipose

namespace NutriForm.Validation.Benchmark

theorem envelope_contains_error (r : Row) (lo : r.low ≤ r.predicted)
    (hi : r.predicted ≤ r.high) :
    r.bestError ≤ |r.predicted-r.observed| ∧
    |r.predicted-r.observed| ≤ max |r.low-r.observed| |r.high-r.observed| := by
  unfold Row.bestError
  constructor
  · apply max_le (abs_nonneg _)
    apply max_le
    · exact (sub_le_sub_right lo r.observed).trans (le_abs_self _)
    · rw [abs_sub_comm]
      exact (sub_le_sub_left hi r.observed).trans (le_abs_self _)
  · rw [abs_eq_max_neg]
    apply max_le
    · exact (sub_le_sub_right hi r.observed).trans ((le_abs_self _).trans (le_max_right ..))
    · exact (neg_le_neg (sub_le_sub_right lo r.observed)).trans
        ((neg_le_abs _).trans (le_max_left ..))

end NutriForm.Validation.Benchmark
