module
public import NutriForm.Validation.StudentTail
public import Mathlib.Analysis.SpecialFunctions.Complex.Arctan
public import Mathlib.Analysis.Real.Pi.Bounds
public import Mathlib.Analysis.SpecificLimits.Normed
import Mathlib.Tactic

/-! A successful `certify` places the published p-value within the returned distance of the
    closed-form two-sided Student t tail at the decoded statistic. The closed form is
    Abramowitz and Stegun 26.7.3–4. This file does not derive it from the t density. -/
public section
namespace NutriForm.Validation.StudentTail
open Real Finset

/-- `Σ_{k < ⌊ν/2⌋} coef k · (ν / (ν + τ²))ᵏ` over the reals. -/
noncomputable def seriesReal (ν : ℕ) (τ : ℝ) : ℝ :=
  ∑ k ∈ range (ν / 2), ((coef (ν % 2 == 1) k : ℚ) : ℝ) * ((ν : ℝ) / ((ν : ℝ) + τ * τ)) ^ k

/-- Two-sided Student t tail for `ν ≥ 1` degrees of freedom at `τ ≥ 0`. -/
noncomputable def tailReal (ν : ℕ) (τ : ℝ) : ℝ :=
  if ν % 2 = 0 then 1 - τ * seriesReal ν τ / Real.sqrt ((ν : ℝ) + τ * τ)
  else 1 - 2 * (Real.arctan (τ / Real.sqrt ν) +
    τ * Real.sqrt ν * seriesReal ν τ / ((ν : ℝ) + τ * τ)) / π

private theorem passed {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard, ok] at h

theorem list_sum_cast (f : ℕ → ℚ) (n : ℕ) :
    ((((List.range n).map f).sum : ℚ) : ℝ) = ∑ k ∈ range n, (f k : ℝ) := by
  induction n with
  | zero => simp
  | succ n ih =>
    rw [List.range_succ, List.map_append, List.sum_append, Rat.cast_add, ih, sum_range_succ]
    simp

theorem coef_nonneg (odd : Bool) (k : ℕ) : 0 ≤ coef odd k := by
  induction k with
  | zero => simp [coef]
  | succ k ih =>
    simp only [coef]
    apply mul_nonneg ih
    split <;> positivity

theorem series_cast (ν : ℕ) (τ : ℚ) :
    ((series ν ((ν : ℚ) / ((ν : ℚ) + τ * τ)) : ℚ) : ℝ) = seriesReal ν τ := by
  unfold series seriesReal
  rw [list_sum_cast]
  push_cast
  rfl

theorem seriesReal_nonneg (ν : ℕ) {τ : ℝ} : 0 ≤ seriesReal ν τ := by
  unfold seriesReal
  refine sum_nonneg fun k _ => mul_nonneg (by exact_mod_cast coef_nonneg _ k) ?_
  apply pow_nonneg
  exact div_nonneg (Nat.cast_nonneg _) (add_nonneg (Nat.cast_nonneg _) (mul_self_nonneg _))

/-! ### Square roots -/

theorem sqrtBox_lo (x : ℚ) (p : ℕ) :
    (sqrtBox x p).lo = ((Nat.sqrt (x * 4 ^ p).floor.toNat : ℕ) : ℚ) / 2 ^ p := rfl

theorem sqrtBox_hi (x : ℚ) (p : ℕ) :
    (sqrtBox x p).hi = ((Nat.sqrt (x * 4 ^ p).floor.toNat + 1 : ℕ) : ℚ) / 2 ^ p := rfl

theorem sqrtBox_sound {x : ℚ} (hx : 0 ≤ x) (p : ℕ) :
    0 ≤ ((sqrtBox x p).lo : ℝ) ∧ ((sqrtBox x p).lo : ℝ) ≤ Real.sqrt x ∧
      Real.sqrt x ≤ ((sqrtBox x p).hi : ℝ) := by
  obtain ⟨N, hN⟩ : ∃ N : ℕ, N = (x * 4 ^ p).floor.toNat := ⟨_, rfl⟩
  obtain ⟨n, hn⟩ : ∃ n : ℕ, n = Nat.sqrt N := ⟨_, rfl⟩
  have hscaled : 0 ≤ x * 4 ^ p := by positivity
  have hfl : (0 : ℤ) ≤ (x * 4 ^ p).floor := Int.floor_nonneg.mpr hscaled
  have hfloor : (N : ℤ) = (x * 4 ^ p).floor := by rw [hN]; exact Int.toNat_of_nonneg hfl
  have hle : (N : ℚ) ≤ x * 4 ^ p := by
    have h := Int.floor_le (x * 4 ^ p)
    have : ((N : ℤ) : ℚ) ≤ x * 4 ^ p := by rw [hfloor]; exact h
    exact_mod_cast this
  have hlt : x * 4 ^ p < (N : ℚ) + 1 := by
    have h := Int.lt_floor_add_one (x * 4 ^ p)
    have : x * 4 ^ p < ((N : ℤ) : ℚ) + 1 := by rw [hfloor]; exact h
    exact_mod_cast this
  have hsq : n * n ≤ N := hn ▸ Nat.sqrt_le N
  have hsucc : N + 1 ≤ (n + 1) * (n + 1) := hn ▸ Nat.lt_succ_sqrt N
  have hlo : ((sqrtBox x p).lo : ℝ) = (n : ℝ) / 2 ^ p := by
    rw [sqrtBox_lo, ← hN, ← hn]; push_cast; rfl
  have hhi : ((sqrtBox x p).hi : ℝ) = ((n : ℝ) + 1) / 2 ^ p := by
    rw [sqrtBox_hi, ← hN, ← hn]; push_cast; rfl
  rw [hlo, hhi]
  have hxr : (0 : ℝ) ≤ x := by exact_mod_cast hx
  have h4 : (4 : ℝ) ^ p = (2 ^ p) ^ 2 := by rw [← pow_mul, mul_comm, pow_mul]; norm_num
  have hleR : (N : ℝ) ≤ (x : ℝ) * (2 ^ p) ^ 2 := by rw [← h4]; exact_mod_cast hle
  have hltR : (x : ℝ) * (2 ^ p) ^ 2 < (N : ℝ) + 1 := by rw [← h4]; exact_mod_cast hlt
  have hsqR : (n : ℝ) * n ≤ N := by exact_mod_cast hsq
  have hsuccR : (N : ℝ) + 1 ≤ ((n : ℝ) + 1) * ((n : ℝ) + 1) := by exact_mod_cast hsucc
  have h2 : (0 : ℝ) < 2 ^ p := by positivity
  refine ⟨by positivity, ?_, ?_⟩
  · rw [Real.le_sqrt (by positivity) hxr, div_pow, div_le_iff₀ (by positivity)]
    nlinarith
  · rw [Real.sqrt_le_left (by positivity), div_pow, le_div_iff₀ (by positivity)]
    nlinarith

theorem sqrtBox_lo_pos {x : ℚ} (hx : 1 ≤ x) (p : ℕ) : 0 < ((sqrtBox x p).lo : ℝ) := by
  have h4 : (4 : ℚ) ^ p ≤ x * 4 ^ p := by
    have : (0 : ℚ) ≤ 4 ^ p := by positivity
    nlinarith
  have hfloor : ((4 ^ p : ℕ) : ℤ) ≤ ⌊x * 4 ^ p⌋ := Int.le_floor.mpr (by push_cast; exact h4)
  have hfloor' : ((4 ^ p : ℕ) : ℤ) ≤ (x * 4 ^ p).floor := hfloor
  have hN : 4 ^ p ≤ (x * 4 ^ p).floor.toNat := by omega
  have hn : 2 ^ p ≤ Nat.sqrt ((x * 4 ^ p).floor.toNat) := by
    rw [Nat.le_sqrt]
    calc 2 ^ p * 2 ^ p = 4 ^ p := by rw [← mul_pow]; norm_num
      _ ≤ _ := hN
  have hpos : (0 : ℝ) < (Nat.sqrt ((x * 4 ^ p).floor.toNat) : ℝ) := by
    have : 0 < 2 ^ p := by positivity
    exact_mod_cast lt_of_lt_of_le this hn
  rw [sqrtBox_lo]
  push_cast
  positivity

/-! ### Arctangent -/

theorem atanPartial_cast (q : ℚ) (n : ℕ) :
    ((atanPartial q n : ℚ) : ℝ) =
      ∑ i ∈ range n, (-1) ^ i * ((q : ℝ) ^ (2 * i + 1) / (2 * i + 1)) := by
  unfold atanPartial
  rw [list_sum_cast]
  refine sum_congr rfl fun i _ => ?_
  simp [atanTerm]

theorem atanSmall_sound {q : ℚ} (h0 : 0 ≤ q) (h1 : q < 1) (n : ℕ) :
    ((atanSmall q n).lo : ℝ) ≤ Real.arctan q ∧ Real.arctan q ≤ ((atanSmall q n).hi : ℝ) := by
  have hq0 : (0 : ℝ) ≤ q := by exact_mod_cast h0
  have hq1 : (q : ℝ) < 1 := by exact_mod_cast h1
  set f : ℕ → ℝ := fun i => (q : ℝ) ^ (2 * i + 1) / (2 * i + 1) with hf
  have hanti : Antitone f := by
    apply antitone_nat_of_succ_le
    intro i
    simp only [hf]
    apply div_le_div₀ (by positivity) (pow_le_pow_of_le_one hq0 hq1.le (by omega))
      (by positivity) (by push_cast; linarith)
  have hnorm : ‖(q : ℝ)‖ < 1 := by rw [Real.norm_eq_abs, abs_of_nonneg hq0]; exact hq1
  have hlim : Filter.Tendsto (fun n => ∑ i ∈ range n, (-1) ^ i * f i) Filter.atTop
      (nhds (Real.arctan q)) := by
    refine (Real.hasSum_arctan hnorm).tendsto_sum_nat.congr fun n => sum_congr rfl fun i _ => ?_
    simp only [hf]
    push_cast
    ring
  have hlo : ((atanSmall q n).lo : ℝ) = ∑ i ∈ range (2 * n), (-1) ^ i * f i := by
    rw [show (atanSmall q n).lo = atanPartial q (2 * n) from rfl, atanPartial_cast]
  have hhi : ((atanSmall q n).hi : ℝ) = ∑ i ∈ range (2 * n + 1), (-1) ^ i * f i := by
    rw [show (atanSmall q n).hi = atanPartial q (2 * n + 1) from rfl, atanPartial_cast]
  rw [hlo, hhi]
  exact ⟨hanti.alternating_series_le_tendsto hlim n, hanti.tendsto_le_alternating_series hlim n⟩

theorem arctan_reduce {q : ℚ} (h0 : 0 ≤ q) :
    Real.arctan q =
      Real.arctan ((1 / 2 : ℚ) : ℝ) + Real.arctan (((2 * q - 1) / (2 + q) : ℚ) : ℝ) := by
  have hq : (0 : ℝ) ≤ q := by exact_mod_cast h0
  have h2q : (2 : ℝ) + q ≠ 0 := (by linarith : (0 : ℝ) < 2 + q).ne'
  have hsmall : ((1 / 2 : ℚ) : ℝ) * (((2 * q - 1) / (2 + q) : ℚ) : ℝ) < 1 := by
    push_cast
    rw [mul_div_assoc', div_lt_one₀ (by linarith)]
    linarith
  rw [Real.arctan_add hsmall]
  congr 1
  push_cast
  field_simp
  ring

theorem atanUnit_sound {q : ℚ} (h0 : 0 ≤ q) (h1 : q ≤ 1) (n : ℕ) :
    ((atanUnit q n).lo : ℝ) ≤ Real.arctan q ∧ Real.arctan q ≤ ((atanUnit q n).hi : ℝ) := by
  by_cases hq : q ≤ 1 / 2
  · have e : atanUnit q n = atanSmall q n := by simp only [atanUnit, hq, ↓reduceIte]
    rw [e]
    exact atanSmall_sound h0 (by linarith) n
  · have hq' : 1 / 2 < q := not_le.mp hq
    have e : atanUnit q n = ⟨(atanSmall (1/2) n).lo + (atanSmall ((2*q - 1) / (2 + q)) n).lo,
        (atanSmall (1/2) n).hi + (atanSmall ((2*q - 1) / (2 + q)) n).hi⟩ := by
      simp only [atanUnit, hq, ↓reduceIte]
    rw [e]
    have hr0 : 0 ≤ (2 * q - 1) / (2 + q) := div_nonneg (by linarith) (by linarith)
    have hr1 : (2 * q - 1) / (2 + q) < 1 := by rw [div_lt_one₀ (by linarith)]; linarith
    have ha := atanSmall_sound (q := 1 / 2) (by norm_num) (by norm_num) n
    have hb := atanSmall_sound hr0 hr1 n
    have hsplit := arctan_reduce h0
    simp only [Rat.cast_add]
    constructor <;> linarith [ha.1, ha.2, hb.1, hb.2]

theorem pi_bounds : (piLo : ℝ) ≤ π ∧ π ≤ (piHi : ℝ) := by
  have lo := Real.pi_gt_d20
  have hi := Real.pi_lt_d20
  constructor
  · rw [show (piLo : ℝ) = 3.14159265358979323846 by norm_num [piLo]]; exact lo.le
  · rw [show (piHi : ℝ) = 3.14159265358979323847 by norm_num [piHi]]; exact hi.le

theorem atanBox_sound {q : ℚ} (h0 : 0 ≤ q) (n : ℕ) :
    ((atanBox q n).lo : ℝ) ≤ Real.arctan q ∧ Real.arctan q ≤ ((atanBox q n).hi : ℝ) := by
  by_cases hq : q ≤ 1
  · have e : atanBox q n = atanUnit q n := by simp only [atanBox, hq, ↓reduceIte]
    rw [e]
    exact atanUnit_sound h0 hq n
  · have hq' : 1 < q := not_le.mp hq
    have e : atanBox q n =
        ⟨piLo / 2 - (atanUnit (1/q) n).hi, piHi / 2 - (atanUnit (1/q) n).lo⟩ := by
      simp only [atanBox, hq, ↓reduceIte]
    rw [e]
    have hpos : (0 : ℚ) < 1 / q := by positivity
    have hb := atanUnit_sound hpos.le (by rw [div_le_one₀ (by linarith)]; exact hq'.le) n
    have hflip : Real.arctan q = π / 2 - Real.arctan ((1 / q : ℚ) : ℝ) := by
      have h := Real.arctan_inv_of_pos (x := ((1 / q : ℚ) : ℝ)) (by exact_mod_cast hpos)
      have hinv : (((1 / q : ℚ) : ℝ))⁻¹ = (q : ℝ) := by push_cast; rw [one_div, inv_inv]
      rw [hinv] at h
      exact h
    have hp := pi_bounds
    push_cast
    constructor <;> linarith [hb.1, hb.2, hp.1, hp.2]

/-! ### The tail -/

theorem evenBox_sound {ν : ℕ} (hν : 1 ≤ ν) {τ : ℚ} (hτ : 0 ≤ τ) :
    ((evenBox ν τ).lo : ℝ) ≤ 1 - τ * seriesReal ν τ / Real.sqrt ((ν : ℝ) + τ * τ) ∧
      1 - τ * seriesReal ν τ / Real.sqrt ((ν : ℝ) + τ * τ) ≤ ((evenBox ν τ).hi : ℝ) := by
  have hτr : (0 : ℝ) ≤ τ := by exact_mod_cast hτ
  have hd1 : (1 : ℚ) ≤ (ν : ℚ) + τ * τ := by
    have : (1 : ℚ) ≤ ν := by exact_mod_cast hν
    nlinarith
  have hr := sqrtBox_sound (x := (ν : ℚ) + τ * τ) (by linarith) 96
  have hlo := sqrtBox_lo_pos hd1 96
  have hcast : ((((ν : ℚ) + τ * τ : ℚ)) : ℝ) = (ν : ℝ) + τ * τ := by push_cast; ring
  rw [hcast] at hr
  have hts : (0 : ℝ) ≤ τ * seriesReal ν τ := mul_nonneg hτr (seriesReal_nonneg ν)
  have hsq : 0 < Real.sqrt ((ν : ℝ) + τ * τ) := lt_of_lt_of_le hlo hr.2.1
  have elo : ((evenBox ν τ).lo : ℝ) =
      1 - τ * seriesReal ν τ / ((sqrtBox ((ν : ℚ) + τ * τ) 96).lo : ℝ) := by
    rw [show (evenBox ν τ).lo = 1 - τ * series ν ((ν : ℚ) / ((ν : ℚ) + τ * τ)) /
      (sqrtBox ((ν : ℚ) + τ * τ)).lo from rfl]
    push_cast [← series_cast]
    rfl
  have ehi : ((evenBox ν τ).hi : ℝ) =
      1 - τ * seriesReal ν τ / ((sqrtBox ((ν : ℚ) + τ * τ) 96).hi : ℝ) := by
    rw [show (evenBox ν τ).hi = 1 - τ * series ν ((ν : ℚ) / ((ν : ℚ) + τ * τ)) /
      (sqrtBox ((ν : ℚ) + τ * τ)).hi from rfl]
    push_cast [← series_cast]
    rfl
  rw [elo, ehi]
  constructor
  · have := div_le_div_of_nonneg_left hts hlo hr.2.1
    linarith
  · have := div_le_div_of_nonneg_left hts hsq hr.2.2
    linarith

theorem oddBox_sound {ν : ℕ} (hν : 1 ≤ ν) {τ : ℚ} (hτ : 0 ≤ τ) :
    ((oddBox ν τ).lo : ℝ) ≤ 1 - 2 * (Real.arctan (τ / Real.sqrt ν) +
        τ * Real.sqrt ν * seriesReal ν τ / ((ν : ℝ) + τ * τ)) / π ∧
      1 - 2 * (Real.arctan (τ / Real.sqrt ν) +
        τ * Real.sqrt ν * seriesReal ν τ / ((ν : ℝ) + τ * τ)) / π ≤ ((oddBox ν τ).hi : ℝ) := by
  have hτr : (0 : ℝ) ≤ τ := by exact_mod_cast hτ
  have hν1 : (1 : ℚ) ≤ ν := by exact_mod_cast hν
  have hνr : (0 : ℝ) < ν := by exact_mod_cast hν
  have ha := sqrtBox_sound (x := (ν : ℚ)) (by linarith) 96
  have halo := sqrtBox_lo_pos hν1 96
  have hcastν : (((ν : ℚ)) : ℝ) = (ν : ℝ) := by push_cast; rfl
  rw [hcastν] at ha
  have hahi : (0 : ℝ) < (sqrtBox (ν : ℚ) 96).hi := lt_of_lt_of_le halo (ha.2.1.trans ha.2.2)
  have hd : (0 : ℝ) < (ν : ℝ) + τ * τ := by nlinarith
  set s := seriesReal ν τ with hs
  have hs0 : 0 ≤ s := seriesReal_nonneg ν
  have hq1 : (0 : ℚ) ≤ τ / (sqrtBox (ν : ℚ) 96).hi :=
    div_nonneg hτ (by exact_mod_cast hahi.le)
  have hq2 : (0 : ℚ) ≤ τ / (sqrtBox (ν : ℚ) 96).lo :=
    div_nonneg hτ (by exact_mod_cast halo.le)
  set alo : ℝ := ((sqrtBox (ν : ℚ) 96).lo : ℝ)
  set ahi : ℝ := ((sqrtBox (ν : ℚ) 96).hi : ℝ)
  have hθ1 := (atanBox_sound hq1 20).1
  have hθ2 := (atanBox_sound hq2 20).2
  have hsqrt : 0 < Real.sqrt ν := Real.sqrt_pos.mpr hνr
  have hmono1 : Real.arctan (((τ / (sqrtBox (ν : ℚ) 96).hi : ℚ)) : ℝ) ≤
      Real.arctan (τ / Real.sqrt ν) := by
    apply Real.arctan_le_arctan_iff.mpr
    push_cast
    exact div_le_div_of_nonneg_left hτr hsqrt ha.2.2
  have hmono2 : Real.arctan (τ / Real.sqrt ν) ≤
      Real.arctan (((τ / (sqrtBox (ν : ℚ) 96).lo : ℚ)) : ℝ) := by
    apply Real.arctan_le_arctan_iff.mpr
    push_cast
    exact div_le_div_of_nonneg_left hτr halo ha.2.1
  have hθ0 : 0 ≤ Real.arctan (τ / Real.sqrt ν) :=
    Real.arctan_nonneg.mpr (div_nonneg hτr (Real.sqrt_nonneg _))
  have hw0 : (0 : ℝ) ≤ τ * s / ((ν : ℝ) + τ * τ) := div_nonneg (mul_nonneg hτr hs0) hd.le
  have hw1 : (τ : ℝ) * alo * s / ((ν : ℝ) + τ * τ) ≤
      τ * Real.sqrt ν * s / ((ν : ℝ) + τ * τ) := by
    have := mul_le_mul_of_nonneg_left ha.2.1 hw0
    calc (τ : ℝ) * alo * s / ((ν : ℝ) + τ * τ) = τ * s / ((ν : ℝ) + τ * τ) * alo := by ring
      _ ≤ τ * s / ((ν : ℝ) + τ * τ) * Real.sqrt ν := this
      _ = τ * Real.sqrt ν * s / ((ν : ℝ) + τ * τ) := by ring
  have hw2 : (τ : ℝ) * Real.sqrt ν * s / ((ν : ℝ) + τ * τ) ≤
      τ * ahi * s / ((ν : ℝ) + τ * τ) := by
    have := mul_le_mul_of_nonneg_left ha.2.2 hw0
    calc (τ : ℝ) * Real.sqrt ν * s / ((ν : ℝ) + τ * τ) =
          τ * s / ((ν : ℝ) + τ * τ) * Real.sqrt ν := by ring
      _ ≤ τ * s / ((ν : ℝ) + τ * τ) * ahi := this
      _ = τ * ahi * s / ((ν : ℝ) + τ * τ) := by ring
  have hW0 : 0 ≤ (τ : ℝ) * Real.sqrt ν * s / ((ν : ℝ) + τ * τ) :=
    div_nonneg (mul_nonneg (mul_nonneg hτr (Real.sqrt_nonneg _)) hs0) hd.le
  set X := Real.arctan (τ / Real.sqrt ν) + τ * Real.sqrt ν * s / ((ν : ℝ) + τ * τ) with hX
  have hX0 : 0 ≤ X := add_nonneg hθ0 hW0
  have elow : ((oddLow ν τ : ℚ) : ℝ) =
      ((atanBox (τ / (sqrtBox (ν : ℚ) 96).hi) 20).lo : ℝ) + τ * alo * s / ((ν : ℝ) + τ * τ) := by
    rw [show oddLow ν τ = (atanBox (τ / (sqrtBox ν).hi)).lo + τ * (sqrtBox ν).lo *
      series ν ((ν : ℚ) / ((ν : ℚ) + τ * τ)) / ((ν : ℚ) + τ * τ) from rfl]
    push_cast
    rw [series_cast]
  have ehigh : ((oddHigh ν τ : ℚ) : ℝ) =
      ((atanBox (τ / (sqrtBox (ν : ℚ) 96).lo) 20).hi : ℝ) + τ * ahi * s / ((ν : ℝ) + τ * τ) := by
    rw [show oddHigh ν τ = (atanBox (τ / (sqrtBox ν).lo)).hi + τ * (sqrtBox ν).hi *
      series ν ((ν : ℚ) / ((ν : ℚ) + τ * τ)) / ((ν : ℚ) + τ * τ) from rfl]
    push_cast
    rw [series_cast]
  have hxlo : ((oddLow ν τ : ℚ) : ℝ) ≤ X := by rw [elow, hX]; linarith
  have hxhi : X ≤ ((oddHigh ν τ : ℚ) : ℝ) := by rw [ehigh, hX]; linarith
  have hp := pi_bounds
  have hpiLo : (0 : ℝ) < piLo := by norm_num [piLo]
  have hpiHi : (0 : ℝ) < piHi := by norm_num [piHi]
  have elo : ((oddBox ν τ).lo : ℝ) = 1 - 2 * ((oddHigh ν τ : ℚ) : ℝ) / piLo := by
    rw [show (oddBox ν τ).lo = 1 - 2 * oddHigh ν τ / piLo from rfl]; push_cast; rfl
  have ehi : ((oddBox ν τ).hi : ℝ) = 1 - 2 * ((oddLow ν τ : ℚ) : ℝ) / piHi := by
    rw [show (oddBox ν τ).hi = 1 - 2 * oddLow ν τ / piHi from rfl]; push_cast; rfl
  rw [elo, ehi]
  constructor
  · have h1 : 2 * X / π ≤ 2 * X / piLo := div_le_div_of_nonneg_left (by linarith) hpiLo hp.1
    have h2 : 2 * X / (piLo : ℝ) ≤ 2 * ((oddHigh ν τ : ℚ) : ℝ) / piLo :=
      div_le_div_of_nonneg_right (by linarith) hpiLo.le
    linarith
  · have h1 : 2 * ((oddLow ν τ : ℚ) : ℝ) / (piHi : ℝ) ≤ 2 * X / piHi :=
      div_le_div_of_nonneg_right (by linarith) hpiHi.le
    have h2 : 2 * X / (piHi : ℝ) ≤ 2 * X / π :=
      div_le_div_of_nonneg_left (by linarith) Real.pi_pos hp.2
    linarith

theorem tailBox_sound {ν : ℕ} (hν : 1 ≤ ν) {τ : ℚ} (hτ : 0 ≤ τ) :
    ((tailBox ν τ).lo : ℝ) ≤ tailReal ν τ ∧ tailReal ν τ ≤ ((tailBox ν τ).hi : ℝ) := by
  by_cases hev : ν % 2 = 0
  · have e : tailBox ν τ = evenBox ν τ := by simp [tailBox, hev]
    rw [e]
    simp only [tailReal, hev, ↓reduceIte]
    exact evenBox_sound hν hτ
  · have e : tailBox ν τ = oddBox ν τ := by simp [tailBox, hev]
    rw [e]
    simp only [tailReal, hev, ↓reduceIte]
    exact oddBox_sound hν hτ

/-- A successful certificate bounds the distance between the published p-value and the
    closed-form tail at the decoded statistic. -/
theorem certify_sound {ν : ℕ} {t p : Float} {e : ℚ} (h : certify ν t p = some e) :
    ∃ τ q : ℚ, Sensitivity.binary64 t = some τ ∧ Sensitivity.binary64 p = some q ∧
      |(q : ℝ) - tailReal ν τ| ≤ e ∧ e ≤ tolerance := by
  simp only [certify, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_, hν, τ, hτ, q, hq, _, hτ0, _, hok, rfl⟩ := h
  have hν' : 0 < ν := by simpa using passed hν
  have hτ0' : 0 ≤ τ := by simpa using passed hτ0
  have hok' := passed hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok'
  refine ⟨τ, q, hτ, hq, ?_, hok'.2⟩
  have hb := tailBox_sound (ν := ν) (by omega) hτ0'
  have hmax1 : ((q : ℝ) - (tailBox ν τ).lo) ≤
      ((max (q - (tailBox ν τ).lo) ((tailBox ν τ).hi - q) : ℚ) : ℝ) := by
    exact_mod_cast le_max_left _ _
  have hmax2 : (((tailBox ν τ).hi : ℝ) - q) ≤
      ((max (q - (tailBox ν τ).lo) ((tailBox ν τ).hi - q) : ℚ) : ℝ) := by
    exact_mod_cast le_max_right _ _
  rw [abs_le]
  constructor <;> linarith [hb.1, hb.2]

end NutriForm.Validation.StudentTail
