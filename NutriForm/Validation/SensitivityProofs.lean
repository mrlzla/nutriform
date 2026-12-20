module
public import NutriForm.Validation.Sensitivity
public import Mathlib.Analysis.Real.Sqrt
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.Sensitivity

private theorem below_sound {p x d : ℚ} (hd : 0 < d) (h : below p x d) :
    (p : ℝ) ≤ (x : ℝ) / Real.sqrt d := by
  have pos : 0 < (d : ℝ) := by exact_mod_cast hd
  have hs := Real.sqrt_pos.mpr pos
  rw [le_div_iff₀ hs]
  unfold below at h
  have facts : ((p : ℝ) ≤ 0 ∧ 0 ≤ (x : ℝ)) ∨
      (0 ≤ (p : ℝ) ∧ 0 ≤ (x : ℝ) ∧ (p : ℝ)*p*d ≤ (x : ℝ)*x) ∨
      ((p : ℝ) ≤ 0 ∧ (x : ℝ) ≤ 0 ∧ (x : ℝ)*x ≤ (p : ℝ)*p*d) := by exact_mod_cast h
  rcases facts with ⟨hp,hx⟩ | ⟨_,hx,hsq⟩ | ⟨hp,_,hsq⟩
  · exact le_trans (mul_nonpos_of_nonpos_of_nonneg hp hs.le) hx
  · apply le_of_sq_le_sq _ hx
    rw [mul_pow, Real.sq_sqrt pos.le, sq, sq]
    exact hsq
  · apply neg_le_neg_iff.mp
    apply le_of_sq_le_sq _ (neg_nonneg.mpr (mul_nonpos_of_nonpos_of_nonneg hp hs.le))
    rw [neg_sq, neg_sq, mul_pow, Real.sq_sqrt pos.le, sq, sq]
    exact hsq

/-- A successful return is within half a millionth of the real expression.
    This implication does not depend on the proposal algorithm being correct. -/
theorem rounded_sound {c x d : ℚ} {n : Int} (h : rounded c x d = some n) :
    |(n : ℝ)/1000000 - ((c : ℝ) + (x : ℝ) / Real.sqrt d)| ≤ 1/2000000 := by
  unfold rounded at h
  split at h
  · contradiction
  have hc : accepts c x d n := of_decide_eq_true (List.find?_some (p := fun k => decide (accepts c x d k)) h)
  obtain ⟨hd,h₁,h₂⟩ := hc
  have lo := below_sound hd h₁
  have hi := below_sound hd h₂
  push_cast at lo hi
  rw [neg_div] at hi
  rw [abs_le]
  constructor <;> linarith

noncomputable def indirectReal (f : Model) (r : ℚ) : ℝ :=
  (f.a : ℝ) * ((f.beta : ℝ) - (r : ℝ)*f.ratio / Real.sqrt (1-(r : ℝ)*r))

/-- The CLI and the study reports use these same two returned integers. -/
theorem evaluate_sound {f : Model} {r : ℚ} {e : Effects} (h : evaluate f r = some e) :
    0 < f.ratio ∧ -1 < r ∧ r < 1 ∧
    |(e.indirect : ℝ)/1000000 - indirectReal f r| ≤ 1/2000000 ∧
    |(e.direct : ℝ)/1000000 - ((f.total : ℝ) - indirectReal f r)| ≤ 1/2000000 := by
  simp only [evaluate, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,hg,i,hi,j,hj,rfl⟩ := h
  have valid : 0 < f.ratio ∧ -1 < r ∧ r < 1 := by
    simp [guard] at hg
    tauto
  refine ⟨valid.1,valid.2.1,valid.2.2,?_,?_⟩
  · have bound := rounded_sound hi
    push_cast at bound
    unfold indirectReal
    convert bound using 3
    ring
  · have bound := rounded_sound hj
    push_cast at bound
    unfold indirectReal
    convert bound using 3
    ring

/-- The contract begins at the bit patterns of the actual regression outputs.
    It makes no claim about how well those coefficients were estimated. -/
theorem evaluateFit_sound {a b t q : Float} {r : ℚ} {e : Effects}
    (h : evaluateFit a b t q r = some e) :
    ∃ f, fromFit a b t q = some f ∧ 0 < f.ratio ∧ -1 < r ∧ r < 1 ∧
      |(e.indirect : ℝ)/1000000 - indirectReal f r| ≤ 1/2000000 ∧
      |(e.direct : ℝ)/1000000 - ((f.total : ℝ) - indirectReal f r)| ≤ 1/2000000 := by
  obtain ⟨f,hf,he⟩ := Option.bind_eq_some_iff.mp h
  exact ⟨f,hf,evaluate_sound he⟩

end NutriForm.Validation.Sensitivity
