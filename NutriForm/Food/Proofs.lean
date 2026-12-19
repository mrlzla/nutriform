module
public import NutriForm.Food.Mechanisms
public import NutriForm.Insulin.MatrixProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring
import Mathlib.Tactic.FieldSimp

public section
namespace NutriForm.Food

theorem portion_composes (q : Quantity) {x y : Rat} (hx : 0 < x) (hy : 0 < y) :
    (q.scale x).scale y = q.scale (x*y) := by
  cases q <;> simp [Quantity.scale, hx.ne', hy.ne', (mul_pos hx hy).ne'] <;> ring

theorem portion_lookup (p : Profile) {size : Rat} {out : Profile}
    (h : p.portion size = some out) (k : String) :
    out.find? k = (p.find? k).map (fun f => {f with amount := f.amount.scale (size/p.basis)}) := by
  have hv : 0 < size ∧ 0 < p.basis := by
    by_contra hn
    simp [Profile.portion,guard,hn] at h
  simp [Profile.portion,guard,hv] at h
  subst out
  simp only [Profile.find?, List.find?_map]
  rfl

theorem unreported_factor (x : Quantity) : retain x none = .missing := rfl

theorem retained_bounds {x r : Rat} (hx : 0 ≤ x) (hr : 0 ≤ r) (ht : r ≤ 1) :
    retain (.value x) (some r) = .value (r*x) ∧ 0 ≤ r*x ∧ r*x ≤ x := by
  exact ⟨by simp [retain,hr,ht,Quantity.scale], mul_nonneg hr hx,
    by simpa using mul_le_mul_of_nonneg_right ht hx⟩

theorem active_partition {x f a b : Rat} (h : available x f = some (a,b)) :
    0 ≤ a ∧ 0 ≤ b ∧ a+b=x := by
  have hv : 0 ≤ x ∧ 0 ≤ f ∧ f ≤ 1 := by
    by_contra hn
    simp [available, guard, hn] at h
  simp [available,guard,hv] at h
  obtain ⟨hx,hf,hu⟩ := hv
  obtain ⟨rfl,rfl⟩ := h
  exact ⟨mul_nonneg hx hf, sub_nonneg.mpr (by simpa using mul_le_mul_of_nonneg_left hu hx),
    by ring⟩

theorem fiber_balance {xs : List Substrate} {a b : Rat} (h : digestFiber xs = some (a,b)) :
    a + b = (xs.map Substrate.grams).sum := by
  induction xs generalizing a b with
  | nil => simp [digestFiber] at h; simp [← h.1, ← h.2]
  | cons x xs ih =>
    cases he : available x.grams x.disappearance with
    | none => simp [digestFiber, List.mapM_cons, he] at h
    | some part =>
      obtain ⟨l,r⟩ := part
      cases ht : (xs.mapM fun t => available t.grams t.disappearance) with
      | none => simp [digestFiber, List.mapM_cons, he, ht] at h
      | some ps =>
        have hb := ih (a := (ps.map Prod.fst).sum) (b := (ps.map Prod.snd).sum)
          (by simp [digestFiber, ht])
        simp [digestFiber, List.mapM_cons, he, ht] at h
        rw [← h.1, ← h.2, List.map_cons, List.sum_cons]
        linarith [(active_partition he).2.2]

theorem vitaminC_range {x : Rat} (h : 0 ≤ x) :
    0 < vitaminCFraction x ∧ vitaminCFraction x ≤ 1 := by
  unfold vitaminCFraction
  have hd : 0 < 36500 + 27*x := by linarith
  exact ⟨div_pos (by decide) hd, (div_le_one₀ hd).mpr (by linarith)⟩

theorem vitaminC_mono {x y : Rat} (hx : 0 ≤ x) (h : x ≤ y) :
    vitaminCFraction y ≤ vitaminCFraction x :=
  div_le_div_of_nonneg_left (by decide) (by linarith) (by linarith)

theorem storage_nonincrease {initial : Rat} (hi : 0 ≤ initial) (n : Nat) :
    0 ≤ reducedAscorbate initial n ∧ reducedAscorbate initial n ≤ initial := by
  have h0 : (0:Rat) ≤ 98/100 := by decide +kernel
  exact ⟨mul_nonneg hi (pow_nonneg h0 n),
    by simpa [reducedAscorbate] using mul_le_mul_of_nonneg_left (pow_le_one₀ h0 (by decide +kernel) (n:=n)) hi⟩

theorem missing_blocks (p : Profile) (t : Term) (h : (p.read t.key t.unit).numeric = none) :
    uptake p 1 [t] = none := by simp [uptake, contribution, h]

theorem curve_balance {p : Profile} {form : Insulin.Matrix.Form} {dose : Rat}
    {terms : List Term} {a : Insulin.Matrix.Absorption} (h : curve p form dose terms = some a) :
    a.bins.sum + a.residual = dose := by
  cases hu : uptake p 1 terms with
  | none => simp [curve, hu] at h
  | some f =>
    simp [curve, hu] at h
    subst a
    rw [Insulin.Matrix.run_conserves]
    simp [Insulin.Matrix.Compartments.total]

theorem matched_size {basis grams total : Rat} (b : 0 < basis) (t : 0 < total) :
    (basis * grams / total) / basis * total = grams := by field_simp

theorem availableC_bounds {x : Rat} (h : 0 ≤ x) : 0 ≤ availableC x ∧ availableC x ≤ x :=
  ⟨mul_nonneg h (vitaminC_range h).1.le,
   by simpa [availableC] using mul_le_mul_of_nonneg_left (vitaminC_range h).2 h⟩

namespace Challenge

/-- For every positive marker concentration there is a slope giving the
same training drop. A fitted contrast by itself cannot identify the marker. -/
theorem marker_fit {x : Rat} (h : 0 < x) :
    ∃ k, coefficient x = some k ∧ trainingDose * slope * (k*x) = fullDrop := by
  have hs : 0 < slope := by decide +kernel
  have hd : 0 < trainingDose := by decide +kernel
  refine ⟨fullDrop / (trainingDose * slope * x), by simp [coefficient,h], ?_⟩
  field_simp

end Challenge
end NutriForm.Food
