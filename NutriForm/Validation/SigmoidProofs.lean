module
public import NutriForm.Validation.Sigmoid
public import Mathlib.Analysis.Complex.Exponential
import Mathlib.Data.Rat.Floor
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.NormNum
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.Logistic

private theorem roundDown_le {scale q : Rat} (hs : 0 < (scale : ℝ)) :
    (roundDown scale q : ℝ) ≤ (q : ℝ) := by
  simp only [roundDown, Rat.cast_div, Rat.cast_intCast]
  apply (div_le_iff₀ hs).2
  rw [← Rat.cast_mul]
  exact_mod_cast (Rat.floor_le (a := q * scale))

private theorem le_roundUp {scale q : Rat} (hs : 0 < (scale : ℝ)) :
    (q : ℝ) ≤ (roundUp scale q : ℝ) := by
  simp only [roundUp, Rat.cast_div, Rat.cast_intCast]
  apply (le_div_iff₀ hs).2
  rw [← Rat.cast_mul]
  exact_mod_cast (Rat.le_ceil (x := q * scale))

private theorem roundDown_nonneg {scale q : Rat} (hs : 0 < (scale : ℝ))
    (hq : 0 ≤ (q : ℝ)) : 0 ≤ (roundDown scale q : ℝ) := by
  simp only [roundDown, Rat.cast_div, Rat.cast_intCast]
  apply div_nonneg _ hs.le
  have h : 0 ≤ ((q * scale : Rat) : ℝ) := by
    rw [Rat.cast_mul]
    exact mul_nonneg hq hs.le
  have hf := Int.floor_nonneg.mpr h
  rw [Rat.floor_cast] at hf
  exact_mod_cast hf

private theorem expScale_pos : 0 < (expScale : ℝ) := by
  unfold expScale expUnits
  positivity

private theorem outputScale_pos : 0 < (outputScale : ℝ) := by
  unfold outputScale
  positivity

private theorem scaledSquare (a : Int) :
    (scaledExp a * scaledExp a) * expScale = ((a * a : Int) : Rat) / expUnits := by
  simp only [scaledExp, expScale, Int.cast_mul]
  have h : (expUnits : Rat) ≠ 0 := by norm_num [expUnits]
  field_simp

private theorem scaleSquareDown (a : Int) :
    scaledExp (a * a / (expUnits : Int)) = roundDown expScale (scaledExp a * scaledExp a) := by
  have h := Rat.floor_intCast_div_natCast (a * a) expUnits
  change (((a * a : Int) : Rat) / expUnits).floor = _ at h
  simp only [scaledExp, roundDown, ← h, ← scaledSquare]

private theorem scaleSquareUp (a : Int) :
    scaledExp (- (-(a * a) / (expUnits : Int))) =
      roundUp expScale (scaledExp a * scaledExp a) := by
  have h := Rat.floor_intCast_div_natCast (-(a * a)) expUnits
  change (((-(a * a) : Int) : Rat) / expUnits).floor = _ at h
  unfold roundUp
  rw [scaledSquare, Rat.ceil_eq_neg_floor_neg, ← neg_div, ← Int.cast_neg, h]
  rfl

private theorem squareExpUnits_sound (n : Nat) (y : ℝ) (lo hi : Int)
    (hl₀ : 0 ≤ (scaledExp lo : ℝ)) (hl : (scaledExp lo : ℝ) ≤ Real.exp y)
    (hu : Real.exp y ≤ (scaledExp hi : ℝ)) :
    0 ≤ (scaledExp (squareExpUnits n (lo, hi)).1 : ℝ) ∧
      (scaledExp (squareExpUnits n (lo, hi)).1 : ℝ) ≤ Real.exp ((2 : ℝ) ^ n * y) ∧
      Real.exp ((2 : ℝ) ^ n * y) ≤ (scaledExp (squareExpUnits n (lo, hi)).2 : ℝ) := by
  induction n generalizing y lo hi with
  | zero => simpa [squareExpUnits] using And.intro hl₀ (And.intro hl hu)
  | succ n ih =>
    rw [squareExpUnits, pow_succ, show (2 : ℝ) ^ n * 2 * y = 2 ^ n * (y + y) by ring]
    apply ih
    · rw [scaleSquareDown]
      exact roundDown_nonneg expScale_pos (by rw [Rat.cast_mul]; exact mul_nonneg hl₀ hl₀)
    · rw [scaleSquareDown]
      apply (roundDown_le expScale_pos).trans
      rw [Rat.cast_mul, Real.exp_add]
      exact mul_le_mul hl hl hl₀ (Real.exp_pos _).le
    · rw [scaleSquareUp]
      apply le_trans _ (le_roundUp expScale_pos)
      rw [Rat.cast_mul, Real.exp_add]
      exact mul_le_mul hu hu (Real.exp_pos _).le ((Real.exp_pos _).le.trans hu)

private theorem expBracket_sound (x : Rat) (hx : 0 ≤ (x : ℝ)) :
    0 ≤ ((expBracket x).1 : ℝ) ∧
      ((expBracket x).1 : ℝ) ≤ Real.exp (-(x : ℝ)) ∧
      Real.exp (-(x : ℝ)) ≤ ((expBracket x).2 : ℝ) := by
  let t : Rat := x / (2 ^ 80)
  have ht : (t : ℝ) = (x : ℝ) / 2 ^ 80 := by simp [t]
  have ht₀ : 0 ≤ (t : ℝ) := by rw [ht]; positivity
  have hl₀ : 0 ≤ ((max 0 (1 - t) : Rat) : ℝ) := by
    rw [Rat.cast_max, Rat.cast_zero]
    exact le_max_left _ _
  have hl : ((max 0 (1 - t) : Rat) : ℝ) ≤ Real.exp (-(t : ℝ)) := by
    rw [Rat.cast_max]
    push_cast
    exact max_le (Real.exp_pos _).le (by linarith [Real.add_one_le_exp (-(t : ℝ))])
  have hu : Real.exp (-(t : ℝ)) ≤ ((1 / (1 + t) : Rat) : ℝ) := by
    push_cast
    rw [Real.exp_neg, ← one_div]
    exact one_div_le_one_div_of_le (by positivity) (by linarith [Real.add_one_le_exp (t : ℝ)])
  have hs := squareExpUnits_sound 80 (-(t : ℝ))
    (max 0 (1 - t) * expScale).floor (1 / (1 + t) * expScale).ceil
    (roundDown_nonneg expScale_pos hl₀) ((roundDown_le expScale_pos).trans hl)
    (hu.trans (le_roundUp expScale_pos))
  have hr : (2 : ℝ) ^ 80 * -(t : ℝ) = -(x : ℝ) := by
    rw [ht]
    ring
  simpa only [expBracket, hr, t] using hs

private theorem positiveBounds_sound (x : Rat) (hx : 0 ≤ (x : ℝ)) :
    (roundDown outputScale (1 / (1 + (expBracket x).2)) : ℝ) ≤
        1 / (1 + Real.exp (-(x : ℝ))) ∧
      1 / (1 + Real.exp (-(x : ℝ))) ≤
        (roundUp outputScale (1 / (1 + (expBracket x).1)) : ℝ) := by
  obtain ⟨hl₀, hl, hu⟩ := expBracket_sound x hx
  constructor
  · apply (roundDown_le outputScale_pos).trans
    push_cast
    exact one_div_le_one_div_of_le (by positivity) (by linarith)
  · apply le_trans _ (le_roundUp outputScale_pos)
    push_cast
    exact one_div_le_one_div_of_le (by positivity) (by linarith)

private theorem sigmoid_reflect (x : ℝ) :
    1 / (1 + Real.exp x) = 1 - 1 / (1 + Real.exp (-x)) := by
  rw [Real.exp_neg]
  have h : 0 < Real.exp x := Real.exp_pos x
  field_simp
  ring

/-- Every returned pair encloses the real sigmoid at the supplied rational logit. -/
theorem bracket_sound {z lo hi : Rat} (h : bracket z = some (lo, hi)) :
    (lo : ℝ) ≤ 1 / (1 + Real.exp (-(z : ℝ))) ∧
      1 / (1 + Real.exp (-(z : ℝ))) ≤ (hi : ℝ) := by
  by_cases hz : 0 ≤ z
  · simp [bracket, hz] at h
    obtain ⟨rfl, rfl⟩ := h
    simpa only [one_div] using positiveBounds_sound z (by exact_mod_cast hz)
  · simp [bracket, hz] at h
    obtain ⟨rfl, rfl⟩ := h
    have hz' : 0 ≤ -z := neg_nonneg.mpr (le_of_not_ge hz)
    obtain ⟨hl, hu⟩ := positiveBounds_sound (-z) (by exact_mod_cast hz')
    have hr := sigmoid_reflect (-(z : ℝ))
    push_cast at hl hu ⊢
    rw [hr]
    simp only [one_div] at hl hu ⊢
    exact ⟨sub_le_sub_left hu 1, sub_le_sub_left hl 1⟩

end NutriForm.Validation.Logistic
