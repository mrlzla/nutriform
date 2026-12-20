module
public import NutriForm.Validation.CalciumKinetics
public import Mathlib.Analysis.SpecialFunctions.Pow.Real
import NutriForm.Validation.SigmoidProofs
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity

public section
namespace NutriForm.Validation.CalciumKinetics
open Sensitivity (binary64)

noncomputable def exactForecast (i : Nat) (k t x : ℝ) : ℝ :=
  if i = 20 then x * Real.exp (k*t)
  else
    let d : ℝ := ((20-i : Nat) : ℝ)
    let q := d/20
    (x^q + q*k*t)^(20/d)

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

private theorem from_sigmoid {z a b : Rat} (h : Logistic.bracket (-z) = some (a,b))
    (ha : (0 : ℝ) < a) :
    1/(b : ℝ)-1 ≤ Real.exp (z : ℝ) ∧ Real.exp (z : ℝ) ≤ 1/(a : ℝ)-1 := by
  have hb := Logistic.bracket_sound h
  simp only [Rat.cast_neg, neg_neg] at hb
  let e := Real.exp (z : ℝ)
  have he : 0 < 1+e := by dsimp [e]; positivity
  have hs : 0 < 1/(1+e) := one_div_pos.mpr he
  have h₁ := one_div_le_one_div_of_le hs hb.2
  have h₂ := one_div_le_one_div_of_le ha hb.1
  change 1/(b : ℝ) - 1 ≤ e ∧ e ≤ 1/(a : ℝ) - 1
  simp only [one_div_div, div_one] at h₁ h₂
  constructor <;> linarith

private theorem powers_enclose {d : Nat} (hd : d ≠ 0) {x k t y lo hi eps : ℝ}
    (hx : 0 ≤ x) (hk : 0 ≤ k) (ht : 0 ≤ t) (hlo : 0 ≤ lo) (hhi : 0 ≤ hi)
    (hy : 0 ≤ y+eps) (hl : lo^20 ≤ x^d) (hh : x^d ≤ hi^20)
    (hL : (max 0 (y-eps))^d ≤ (lo+(d:ℝ)/20*k*t)^20)
    (hU : (hi+(d:ℝ)/20*k*t)^20 ≤ (y+eps)^d) :
    |y - (x^((d:ℝ)/20)+(d:ℝ)/20*k*t)^(20/(d:ℝ))| ≤ eps := by
  let q : ℝ := (d:ℝ)/20
  let u := x^q
  let shift := q*k*t
  let v := (u+shift)^(20/(d:ℝ))
  have hdR : (d:ℝ) ≠ 0 := by exact_mod_cast hd
  have hu : 0 ≤ u := Real.rpow_nonneg hx _
  have hs : 0 ≤ shift := by dsimp [shift,q]; positivity
  have huv : 0 ≤ u+shift := add_nonneg hu hs
  have hv : 0 ≤ v := Real.rpow_nonneg huv _
  have hu20 : u^20 = x^d := by
    dsimp [u,q]
    rw [← Real.rpow_natCast x]
    calc
      (x^((d:ℝ)/20))^20 = x^(((d:ℝ)/20)*20) := by
        rw [Real.rpow_mul hx, ← Real.rpow_natCast]
        norm_num
      _ = x^(d:ℝ) := by congr 1; ring
  have hvd : v^d = (u+shift)^20 := by
    dsimp [v]
    rw [← Real.rpow_natCast, ← Real.rpow_mul huv]
    have eq : 20/(d:ℝ)*(d:ℝ) = 20 := div_mul_cancel₀ _ hdR
    rw [eq, ← Nat.cast_ofNat (R := ℝ) (n := 20), Real.rpow_natCast]
  rw [← hu20] at hl hh
  have hlu := (pow_le_pow_iff_left₀ hlo hu (by decide : (20:Nat) ≠ 0)).mp hl
  have huh := (pow_le_pow_iff_left₀ hu hhi (by decide : (20:Nat) ≠ 0)).mp hh
  have l := pow_le_pow_left₀ (add_nonneg hlo hs) (add_le_add_left hlu shift) 20
  have h := pow_le_pow_left₀ huv (add_le_add_left huh shift) 20
  have hL' := hL.trans l
  have hU' := h.trans hU
  rw [← hvd] at hL' hU'
  have lv := (pow_le_pow_iff_left₀ (le_max_left 0 _) hv hd).mp hL'
  have vu := (pow_le_pow_iff_left₀ hv hy hd).mp hU'
  change |y-v| ≤ eps
  have yv := (le_max_right 0 (y-eps)).trans lv
  exact abs_le.mpr ⟨by linarith, by linarith⟩

/-- Acceptance bounds the actual binary64 forecast against the exact
    integrated growth equation at the intended grid fraction. -/
theorem checkForecast_sound {i : Nat} {k t x : Float}
    (h : checkForecast i k t x = some ()) :
    ∃ actual xq kq tq,
      binary64 (forecast (Float.ofNat i / 20) k t x) = some actual ∧
      binary64 x = some xq ∧ binary64 k = some kq ∧ binary64 t = some tq ∧
      |(actual : ℝ) - exactForecast i (kq : ℝ) (tq : ℝ) (xq : ℝ)| ≤
        (forecastTolerance : ℝ) := by
  simp only [checkForecast, bind, Option.bind_eq_some_iff] at h
  obtain ⟨y,hy,xq,hx,kq,hk,tq,ht,_,hg,rest⟩ := h
  have hg := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
  obtain ⟨⟨⟨⟨hi,hx₀⟩,hk₀⟩,ht₀⟩,hy₀⟩ := hg
  have hxR : (0 : ℝ) ≤ xq := by exact_mod_cast hx₀
  refine ⟨y,xq,kq,tq,hy,hx,hk,ht,?_⟩
  by_cases hex : i = 20
  · simp only [beq_iff_eq, hex, ite_true, Option.bind_eq_some_iff] at rest
    obtain ⟨⟨a,b⟩, hab, ok⟩ := rest
    have ok := guard_ok ok
    simp only [Bool.and_eq_true, decide_eq_true_eq] at ok
    obtain ⟨⟨ha,hlo⟩,hhi⟩ := ok
    have haR : (0 : ℝ) < a := by exact_mod_cast ha
    obtain ⟨l,u⟩ := from_sigmoid hab haR
    rw [Rat.cast_mul] at l u
    have l := mul_le_mul_of_nonneg_left l hxR
    have u := mul_le_mul_of_nonneg_left u hxR
    have hlo : (y : ℝ) - forecastTolerance ≤ (xq : ℝ)*(1/(b : ℝ)-1) := by
      exact_mod_cast hlo
    have hhi : (xq : ℝ)*(1/(a : ℝ)-1) ≤ (y : ℝ) + forecastTolerance := by
      exact_mod_cast hhi
    rw [exactForecast, ite_eq_left hex]
    exact abs_le.mpr ⟨by linarith [u.trans hhi], by linarith [hlo.trans l]⟩
  · simp only [beq_iff_eq, hex, ite_false, Option.bind_eq_some_iff] at rest
    obtain ⟨inner, hInner, ok⟩ := rest
    have ok := guard_ok ok
    simp only [Bool.and_eq_true, decide_eq_true_eq] at ok
    obtain ⟨⟨⟨⟨ha,hlo⟩,hhi⟩,hL⟩,hU⟩ := ok
    let d : Nat := 20-i
    let slack : Rat := max 1 inner / 100000000000000
    let lo : Rat := max 0 (inner-slack)
    let hi : Rat := inner+slack
    have hLo : 0 ≤ lo := le_max_left _ _
    have hY : 0 ≤ y+forecastTolerance := add_nonneg hy₀ (by decide +kernel)
    rw [exactForecast, ite_eq_right hex]
    have hd : d ≠ 0 := by dsimp [d]; omega
    apply powers_enclose (d := d) (lo := (lo : ℝ)) (hi := (hi : ℝ)) hd hxR
    · exact_mod_cast hk₀
    · exact_mod_cast ht₀
    · exact_mod_cast hLo
    · dsimp [hi, slack]; exact_mod_cast ha
    · exact_mod_cast hY
    · dsimp [lo, slack, d]; exact_mod_cast hlo
    · dsimp [hi, slack, d]; exact_mod_cast hhi
    · have hr := (Rat.cast_le (K := ℝ)).2 hL
      dsimp only [lo, slack, d]
      push_cast at hr ⊢
      exact hr
    · have hr := (Rat.cast_le (K := ℝ)).2 hU
      dsimp only [hi, slack, d]
      push_cast at hr ⊢
      exact hr

end NutriForm.Validation.CalciumKinetics
