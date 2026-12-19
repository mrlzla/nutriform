module
public import NutriForm.Insulin.ResponseProofs
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin

/-- An infinity of production/disposal pairs preserve the observed net
    infusion. A tracer measurement of one flux resolves the ambiguity. -/
theorem equal_shift_required (f : Flux) (extra : Rat) :
    (Flux.mk (f.production + extra) (f.disposal + extra)).required = f.required := by
  unfold Flux.required
  ring

theorem disposal_of_tracer (f : Flux) (infusion : Rat) (h : f.net infusion = 0) :
    f.disposal = infusion + f.production := by
  unfold Flux.net at h
  linarith

/-- The unclipped part of a capped linear dose curve can be inverted. -/
theorem liver_half_response_unique {a b i : Rat}
    (ha : 0 < a) (hb : 0 < b) (hi : 0 < i)
    (visible : 0 < liverFraction a i)
    (same : liverFraction a i = liverFraction b i) : a = b := by
  have other : 0 < liverFraction b i := same ▸ visible
  unfold liverFraction at visible other same
  have h1 := (lt_max_iff.mp visible).resolve_left (lt_irrefl _)
  have h2 := (lt_max_iff.mp other).resolve_left (lt_irrefl _)
  rw [max_eq_right h1.le, max_eq_right h2.le] at same
  have h : i / (2*a) = i / (2*b) := by linarith
  field_simp at h
  linarith

/-- In the floor region even noiseless suppression cannot separate doses. -/
theorem liver_floor_tie {a b i : Rat}
    (ha : 0 < a) (hb : 0 < b) (hi : 2*a ≤ i) (hj : 2*b ≤ i) :
    liverFraction a i = liverFraction b i := by
  rw [(full_suppression_iff ha).mpr hi, (full_suppression_iff hb).mpr hj]

/-- In the oral pulse, swapping the two rates swaps the two exponential
    values too. This identity concerns exact arithmetic, not Float rounding. -/
theorem oral_kernel_exchange (appearance recovery expA expR : Rat) :
    (expR - expA) / (appearance - recovery) =
    (expA - expR) / (recovery - appearance) := by
  rw [← neg_sub expA expR, ← neg_sub recovery appearance, neg_div_neg_eq]

end NutriForm.Insulin
