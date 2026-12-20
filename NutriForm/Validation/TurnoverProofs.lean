module
public import NutriForm.Validation.TurnoverUncertainty
public import Mathlib.Analysis.SpecialFunctions.Pow.Real
import NutriForm.Validation.SigmoidProofs
import Mathlib.Tactic.Linarith

/-! Exact error bounds on the retained fraction in the aggregate sensitivity
    scenarios. The decoded inputs specify the real equation. -/
public section
namespace NutriForm.Validation.TurnoverUncertainty
open Logistic (expBracket)
open Sensitivity (binary64)

noncomputable def exactRemaining (f s t : ℝ) : ℝ :=
  let a := f*s
  a + (1-a) * (((f-a)/(1-a)) ^ t)

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

theorem decayBounds_sound {base proposal lo hi : Rat}
    (h : decayBounds base proposal = some (lo,hi)) (hb : (0 : ℝ) < base) :
    0 ≤ (lo : ℝ) ∧ (lo : ℝ) ≤ -Real.log (base : ℝ) ∧
      -Real.log (base : ℝ) ≤ (hi : ℝ) := by
  simp only [decayBounds, bind, Option.bind_eq_some_iff, pure, Option.some.injEq,
    Prod.mk.injEq] at h
  obtain ⟨_,hg,rfl,rfl⟩ := h
  have hg := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
  obtain ⟨⟨hh,hleft⟩,hright⟩ := hg
  let l := max (0 : Rat) (proposal - max 1 proposal / 1000000000000)
  let r := proposal + max 1 proposal / 1000000000000
  have hl₀ : 0 ≤ (l : ℝ) := by exact_mod_cast (le_max_left 0 (proposal - max 1 proposal / 1000000000000))
  have hr₀ : 0 ≤ (r : ℝ) := by exact_mod_cast hh
  have hleft : (base : ℝ) ≤ ((expBracket l).1 : ℝ) := by exact_mod_cast hleft
  have hright : ((expBracket r).2 : ℝ) ≤ (base : ℝ) := by exact_mod_cast hright
  have hl := hleft.trans (Logistic.expBracket_sound l hl₀).2.1
  have hr := (Logistic.expBracket_sound r hr₀).2.2.trans hright
  rw [← Real.exp_log hb] at hl hr
  have hlo := Real.exp_le_exp.mp hl
  have hhi := Real.exp_le_exp.mp hr
  change 0 ≤ (l : ℝ) ∧ (l : ℝ) ≤ -Real.log (base : ℝ) ∧ -Real.log (base : ℝ) ≤ (r : ℝ)
  exact ⟨hl₀,by linarith,by linarith⟩

theorem checkRemaining_sound {fraction floorShare elapsed proposal actual : Float}
    (h : checkRemaining fraction floorShare elapsed proposal actual = some ()) :
    ∃ f s t y, binary64 fraction = some f ∧ binary64 floorShare = some s ∧
      binary64 elapsed = some t ∧ binary64 actual = some y ∧
      |(y : ℝ) - exactRemaining (f : ℝ) (s : ℝ) (t : ℝ)| ≤ (remainingTolerance : ℝ) := by
  simp only [checkRemaining, bind, Option.bind_eq_some_iff] at h
  obtain ⟨f,hf,s,hs,t,ht,p,_,y,hy,_,hg,⟨lo,hi⟩,hd,hcheck⟩ := h
  have hg := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
  obtain ⟨⟨⟨_,ha⟩,hbase⟩,ht₀⟩ := hg
  let a : Rat := f*s
  let base : Rat := (f-a)/(1-a)
  have hbaseR : (0 : ℝ) < base := by exact_mod_cast hbase
  have htR : (0 : ℝ) ≤ t := by exact_mod_cast ht₀
  have hA : (a : ℝ) < 1 := by exact_mod_cast ha
  have hA₁ : 0 ≤ 1 - (a : ℝ) := by linarith
  obtain ⟨hl₀,hl,hh⟩ := decayBounds_sound hd hbaseR
  have hh₀ : 0 ≤ (hi : ℝ) := hl₀.trans (hl.trans hh)
  have hlt : 0 ≤ ((lo*t : Rat) : ℝ) := by rw [Rat.cast_mul]; exact mul_nonneg hl₀ htR
  have hht : 0 ≤ ((hi*t : Rat) : ℝ) := by rw [Rat.cast_mul]; exact mul_nonneg hh₀ htR
  have hlExp := (Logistic.expBracket_sound (hi*t) hht).2.1
  have hhExp := (Logistic.expBracket_sound (lo*t) hlt).2.2
  rw [Rat.cast_mul] at hlExp hhExp
  have e₁ : -(hi : ℝ)*(t : ℝ) ≤ Real.log (base : ℝ) * (t : ℝ) :=
    mul_le_mul_of_nonneg_right (by linarith) htR
  have e₂ : Real.log (base : ℝ) * (t : ℝ) ≤ -(lo : ℝ)*(t : ℝ) :=
    mul_le_mul_of_nonneg_right (by linarith) htR
  rw [← neg_mul] at hlExp hhExp
  have lower := hlExp.trans (Real.exp_le_exp.mpr e₁)
  have upper := (Real.exp_le_exp.mpr e₂).trans hhExp
  have hflo := add_le_add_right (mul_le_mul_of_nonneg_left lower hA₁) (a : ℝ)
  have hfhi := add_le_add_right (mul_le_mul_of_nonneg_left upper hA₁) (a : ℝ)
  have hcheck := guard_ok hcheck
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hcheck
  obtain ⟨h₁,h₂⟩ := hcheck
  have h₁' : (y : ℝ) - remainingTolerance ≤
      (a : ℝ) + (1-(a : ℝ)) * ((expBracket (hi*t)).1 : ℝ) := by
    exact_mod_cast h₁
  have h₂' : (a : ℝ) + (1-(a : ℝ)) * ((expBracket (lo*t)).2 : ℝ) ≤
      (y : ℝ) + remainingTolerance := by exact_mod_cast h₂
  refine ⟨f,s,t,y,hf,hs,ht,hy,?_⟩
  have eq : exactRemaining (f : ℝ) (s : ℝ) (t : ℝ) =
      (a : ℝ) + (1-(a : ℝ))*Real.exp (Real.log (base : ℝ)*(t : ℝ)) := by
    have ha_cast : (a : ℝ) = (f : ℝ)*(s : ℝ) := by simp [a]
    have hb_cast : (base : ℝ) = ((f : ℝ)-(a : ℝ))/(1-(a : ℝ)) := by
      simp only [base, Rat.cast_div, Rat.cast_sub, Rat.cast_one]
    simp only [exactRemaining]
    rw [← ha_cast, ← hb_cast, Real.rpow_def_of_pos hbaseR]
  rw [eq]
  exact abs_le.mpr ⟨by linarith [hfhi.trans h₂'],by linarith [h₁'.trans hflo]⟩

/-- Every returned binary64 scenario lies within 1e-8 of the real
    constant-source curve at the exact decoded inputs. -/
theorem remaining_sound {fraction floorShare elapsed actual : Float}
    (h : remaining fraction floorShare elapsed = some actual) :
    ∃ f s t y, binary64 fraction = some f ∧ binary64 floorShare = some s ∧
      binary64 elapsed = some t ∧ binary64 actual = some y ∧
      |(y : ℝ) - exactRemaining (f : ℝ) (s : ℝ) (t : ℝ)| ≤ (remainingTolerance : ℝ) := by
  simp only [remaining, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,_,ok,hcheck,rfl⟩ := h
  cases ok
  exact checkRemaining_sound hcheck

end NutriForm.Validation.TurnoverUncertainty
