module
public import NutriForm.Validation.CalciumUncertainty
public import NutriForm.Validation.PredictionProofs
public import Mathlib.Analysis.Real.Sqrt
import Mathlib.Data.Rat.Cast.Order
import Mathlib.Tactic.Linarith

/-! Contracts for the deployed calcium calibration and exact interval checks. -/
public section
namespace NutriForm.Validation.CalciumUncertainty
open Prediction (Band)
open Artery (CT)
open Sensitivity (binary64)

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases hp : p
  · exact hp
  · simp [guard,hp] at h

theorem bootstrapQuantiles_sound {xs : Array Float} {lo hi : Float}
    (h : bootstrapQuantiles xs = some (lo,hi)) :
    xs.size = 1000 ∧ lo.isFinite = true ∧ hi.isFinite = true ∧
    (xs.mergeSort (· ≤ ·))[24]? = some lo ∧
    (xs.mergeSort (· ≤ ·))[974]? = some hi := by
  simp only [bootstrapQuantiles, bind, Option.bind_eq_some_iff, pure, Option.some.injEq,
    Prod.mk.injEq] at h
  obtain ⟨_,hg,_,hl,_,hh,rfl,rfl⟩ := h
  have hg := guard_ok hg
  rw [Bool.and_eq_true, beq_iff_eq] at hg
  refine ⟨hg.1,?_,?_,hl,hh⟩
  · obtain ⟨bound,eq⟩ := Array.getElem?_eq_some_iff.mp hl
    have mem := Array.mem_mergeSort.mp (eq ▸ Array.getElem_mem bound)
    obtain ⟨i,hi,rfl⟩ := Array.mem_iff_getElem.mp mem
    exact Array.all_eq_true.mp hg.2 i hi
  · obtain ⟨bound,eq⟩ := Array.getElem?_eq_some_iff.mp hh
    have mem := Array.mem_mergeSort.mp (eq ▸ Array.getElem_mem bound)
    obtain ⟨i,hi,rfl⟩ := Array.mem_iff_getElem.mp mem
    exact Array.all_eq_true.mp hg.2 i hi

theorem predictChecked_sound {c : Calibrated} {x : Float} {b : Band}
    (h : c.predictChecked x = some b) :
    b = c.predict x ∧ x.isFinite = true ∧ 0 ≤ x ∧ b.valid = true := by
  simp only [Calibrated.predictChecked, bind, Option.bind_eq_some_iff, pure,
    Option.some.injEq] at h
  obtain ⟨_, hx, _, hb, rfl⟩ := h
  have inputs := guard_ok hx
  simp only [Bool.and_eq_true, decide_eq_true_eq] at inputs
  exact ⟨rfl,inputs.1,inputs.2,guard_ok hb⟩

theorem calibrationScore_sound {m : Model} {r : Rule} {s : Style} {row : CT}
    {score : Float} (h : calibrationScore m r s row = some score) :
    let band := initialBand m r s row.start
    let scale := s.scale row.start
    score = band.miss row.finish / scale ∧ band.valid = true ∧
      scale.isFinite = true ∧ 0 < scale := by
  simp only [calibrationScore, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_, hg, rfl⟩ := h
  have hg := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
  exact ⟨rfl, hg.1.1, hg.1.2, hg.2⟩

/-- The returned cutoff is the requested rank of scores calculated from
    the calibration rows using the supplied frozen model. -/
theorem calibrate_sound {m : Model} {r : Rule} {s : Style} {rows : Array CT}
    {c : Calibrated} (h : calibrate m r s rows = some c) :
    c.model = m ∧ c.rule = r ∧ c.style = s ∧ valid rows = true ∧
    (s != .envelope || r == .near) = true ∧
    ∃ scores, rows.mapM (calibrationScore m r s) = some scores ∧
      9 ≤ scores.size ∧ c.cutoff ∈ scores ∧ c.cutoff.isFinite = true ∧ 0 ≤ c.cutoff ∧
      (scores.mergeSort (· ≤ ·))[Prediction.rank90 scores.size - 1]? = some c.cutoff := by
  simp only [calibrate, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,hg,scores,hs,cutoff,hq,rfl⟩ := h
  have hg := guard_ok hg
  rw [Bool.and_eq_true] at hg
  obtain ⟨hn,hm,hf,hp⟩ := Prediction.cutoff90_sound hq
  exact ⟨rfl,rfl,rfl,hg.1,hg.2,scores,hs,hn,hm,hf,hp,Prediction.cutoff90_rank hq⟩

theorem calibrateVerified_checks {m : Model} {r : Rule} {s : Style} {rows : Array CT}
    {c : Calibrated} (h : calibrateVerified m r s rows = some c) :
    calibrate m r s rows = some c ∧
      ∀ row ∈ rows, checkedScore m r s row = some () := by
  simp only [calibrateVerified, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,hc,_,hg,rfl⟩ := h
  refine ⟨hc,?_⟩
  intro row hrow
  obtain ⟨i,hi,rfl⟩ := Array.mem_iff_getElem.mp hrow
  have ok := Array.all_eq_true.mp (guard_ok hg) i hi
  cases hscore : checkedScore m r s rows[i] <;> simp_all

theorem predictVerified_checks {c : Calibrated} {x : Float} {b : Band}
    (h : c.predictVerified x = some b) :
    c.predictChecked x = some b ∧ checkedExpansion c x = some () := by
  simp only [Calibrated.predictVerified, bind, Option.bind_eq_some_iff, pure,
    Option.some.injEq] at h
  obtain ⟨_,hb,ok,he,rfl⟩ := h
  cases ok
  exact ⟨hb,he⟩

theorem scaleBounds_sound {s : Style} {x estimate : Rat} {b : ScaleBounds}
    (h : scaleBounds s x estimate = some b) :
    0 < (b.lower : ℝ) ∧ (b.lower : ℝ) ≤ √(scaleSquare s x : ℝ) ∧
      √(scaleSquare s x : ℝ) ≤ (b.upper : ℝ) := by
  simp only [scaleBounds, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_, hg, rfl⟩ := h
  have hg := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
  obtain ⟨⟨hl, hm⟩, hh⟩ := hg
  let lo : ℝ := ((estimate - (1:Rat)/1000000000000 : Rat) : ℝ)
  let hi : ℝ := ((estimate + (1:Rat)/1000000000000 : Rat) : ℝ)
  have hlo : 0 < lo := by dsimp [lo]; exact_mod_cast hl
  have hhi : 0 ≤ hi := by
    have hr : (0 : Rat) ≤ estimate + 1/1000000000000 := by linarith
    dsimp [hi]
    exact_mod_cast hr
  have hlow : lo*lo ≤ (scaleSquare s x : ℝ) := by dsimp [lo]; exact_mod_cast hm
  have hhigh : (scaleSquare s x : ℝ) ≤ hi*hi := by dsimp [hi]; exact_mod_cast hh
  have hpos : 0 ≤ (scaleSquare s x : ℝ) := (mul_nonneg hlo.le hlo.le).trans hlow
  have hsqrt := Real.sq_sqrt hpos
  have hroot := Real.sqrt_nonneg (scaleSquare s x : ℝ)
  change 0 < lo ∧ lo ≤ √(scaleSquare s x : ℝ) ∧ √(scaleSquare s x : ℝ) ≤ hi
  refine ⟨hlo, ?_, ?_⟩
  · by_contra! h
    nlinarith [mul_pos (sub_pos.mpr h) (show 0 < lo + √(scaleSquare s x : ℝ) by linarith)]
  · by_contra! h
    nlinarith [mul_pos (sub_pos.mpr h) (show 0 < √(scaleSquare s x : ℝ) + hi by linarith)]

/-- Error measured against exact normalization of the deployed initial band. -/
theorem checkedScore_sound {m : Model} {r : Rule} {s : Style} {row : CT}
    (h : checkedScore m r s row = some ()) :
    ∃ actual start y b,
      (calibrationScore m r s row >>= binary64) = some actual ∧
      binary64 row.start = some start ∧ binary64 row.finish = some y ∧
      RationalBand.read (initialBand m r s row.start) = some b ∧
      |(actual : ℝ) - (b.miss y : ℝ) / √(scaleSquare s start : ℝ)| ≤
        (intervalTolerance : ℝ) := by
  simp only [checkedScore, bind, Option.bind_eq_some_iff] at h
  obtain ⟨actual, ⟨score, hscore, ha⟩, start, hx, y, hy, b, hb,
    scale, ⟨estimate, he, hs⟩, hg⟩ := h
  have ⟨hp, hl, hu⟩ := scaleBounds_sound hs
  have hf := guard_ok hg
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hf
  have h₁ : (actual : ℝ) - intervalTolerance ≤
      (b.miss y : ℝ) / (scale.upper : ℝ) := by exact_mod_cast hf.1
  have h₂ : (b.miss y : ℝ) / (scale.lower : ℝ) ≤
      (actual : ℝ) + intervalTolerance := by exact_mod_cast hf.2
  have hm : 0 ≤ (b.miss y : ℝ) := by exact_mod_cast (le_max_left 0 (max (b.lower-y) (y-b.upper)))
  refine ⟨actual,start,y,b, ?_,hx,hy,hb,?_⟩
  · simp [hscore, ha]
  · have below := h₁.trans (div_le_div_of_nonneg_left hm (hp.trans_le hl) hu)
    have above := (div_le_div_of_nonneg_left hm hp hl).trans h₂
    exact abs_le.mpr ⟨by linarith, by linarith⟩

/-- Each endpoint differs from exact expansion of the deployed initial band
    by at most one hundred-millionth of an outcome unit. -/
theorem checkedExpansion_sound {c : Calibrated} {input : Float}
    (h : checkedExpansion c input = some ()) :
    ∃ actual x initial q,
      (c.predictChecked input >>= RationalBand.read) = some actual ∧
      binary64 input = some x ∧
      RationalBand.read (initialBand c.model c.rule c.style input) = some initial ∧
      binary64 c.cutoff = some q ∧
      let radius := (q : ℝ) * √(scaleSquare c.style x : ℝ)
      |(actual.lower : ℝ) - max 0 ((initial.lower : ℝ) - radius)| ≤
        (intervalTolerance : ℝ) ∧
      |(actual.upper : ℝ) - ((initial.upper : ℝ)+radius)| ≤ (intervalTolerance : ℝ) := by
  simp only [checkedExpansion, bind, Option.bind_eq_some_iff] at h
  obtain ⟨actual, ⟨band, hb, ha⟩, x, hx, initial, hi, q, hq,
    scale, ⟨estimate, he, hs⟩, _, hg, hh⟩ := h
  have ⟨_, hl, hu⟩ := scaleBounds_sound hs
  have hq₀ : (0 : ℝ) ≤ q := by exact_mod_cast (guard_ok hg)
  have hlo := mul_le_mul_of_nonneg_left hl hq₀
  have hhi := mul_le_mul_of_nonneg_left hu hq₀
  have hh := guard_ok hh
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hh
  obtain ⟨⟨⟨h₁,h₂⟩,h₃⟩,h₄⟩ := hh
  have h₁' : (actual.lower : ℝ) - intervalTolerance ≤
      max 0 ((initial.lower : ℝ) - (q : ℝ)*scale.upper) := by exact_mod_cast h₁
  have h₂' : max 0 ((initial.lower : ℝ) - (q : ℝ)*scale.lower) ≤
      (actual.lower : ℝ) + intervalTolerance := by exact_mod_cast h₂
  have h₃' : (actual.upper : ℝ) - intervalTolerance ≤
      (initial.upper : ℝ) + (q : ℝ)*scale.lower := by exact_mod_cast h₃
  have h₄' : (initial.upper : ℝ) + (q : ℝ)*scale.upper ≤
      (actual.upper : ℝ) + intervalTolerance := by exact_mod_cast h₄
  refine ⟨actual,x,initial,q,by simp [hb,ha],hx,hi,hq,?_⟩
  dsimp only
  constructor
  · have below := h₁'.trans (max_le_max_left 0 (sub_le_sub_left hhi _))
    have above := (max_le_max_left 0 (sub_le_sub_left hlo _)).trans h₂'
    exact abs_le.mpr ⟨by linarith, by linarith⟩
  · have below := h₃'.trans (add_le_add_right hlo _)
    have above := (add_le_add_right hhi _).trans h₄'
    exact abs_le.mpr ⟨by linarith, by linarith⟩

end NutriForm.Validation.CalciumUncertainty
