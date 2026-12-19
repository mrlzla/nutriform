module

public import NutriForm.Scenarios
public import Mathlib.Algebra.BigOperators.Group.List.Basic
public import Mathlib.Algebra.Order.Field.Rat
public import Mathlib.Tactic.NormNum

@[expose] public section

/-!
# Erythemally weighted ultraviolet exposure

A profile models irradiance on a horizontal surface using exact, piecewise
constant UV Index values. The Global Solar UV Index equals 40 times the
erythemally weighted irradiance in W/m². Integrating over minutes therefore
multiplies UV Index-minutes by 60/40 to obtain J/m².

Source [WHO, Global Solar UV Index, Annex C](https://iris.who.int/bitstream/handle/10665/42459/9241590076.pdf#page=25).
-/

namespace NutriForm.UV

/-- An interval of constant UV Index, with duration measured in minutes. -/
structure Segment where
  minutes : Rat
  uvIndex : Rat
  minutes_nonneg : 0 ≤ minutes
  uvIndex_nonneg : 0 ≤ uvIndex

abbrev Profile := List Segment

namespace Profile

def durationMinutes (p : Profile) : Rat :=
  (p.map Segment.minutes).sum

def doseUVIMinutes (p : Profile) : Rat :=
  (p.map fun s => s.uvIndex * s.minutes).sum

/-- Erythemally weighted radiant exposure in J/m². -/
def doseJPerM2 (p : Profile) : Rat :=
  (3 / 2 : Rat) * p.doseUVIMinutes

def IndexBoundedBy (p : Profile) (maxIndex : Rat) : Prop :=
  ∀ s ∈ p, s.uvIndex ≤ maxIndex

def constant (minutes uvIndex : Rat) (hMinutes : 0 ≤ minutes) (hIndex : 0 ≤ uvIndex) :
    Profile :=
  [⟨minutes, uvIndex, hMinutes, hIndex⟩]

@[simp] theorem durationMinutes_constant (minutes uvIndex : Rat)
    (hMinutes : 0 ≤ minutes) (hIndex : 0 ≤ uvIndex) :
    (constant minutes uvIndex hMinutes hIndex).durationMinutes = minutes := by
  simp [durationMinutes, constant]

@[simp] theorem doseJPerM2_constant (minutes uvIndex : Rat)
    (hMinutes : 0 ≤ minutes) (hIndex : 0 ≤ uvIndex) :
    (constant minutes uvIndex hMinutes hIndex).doseJPerM2 =
      (3 / 2 : Rat) * uvIndex * minutes := by
  simp [doseJPerM2, doseUVIMinutes, constant, mul_assoc]

private theorem doseUVIMinutes_le (p : Profile) {maxIndex : Rat}
    (h : p.IndexBoundedBy maxIndex) :
    p.doseUVIMinutes ≤ maxIndex * p.durationMinutes := by
  induction p with
  | nil => simp [doseUVIMinutes, durationMinutes]
  | cons s rest ih =>
    have hSegment := mul_le_mul_of_nonneg_right (h s (by simp)) s.minutes_nonneg
    have hRest := ih (fun segment hm => h segment (List.mem_cons_of_mem _ hm))
    simpa only [doseUVIMinutes, durationMinutes, List.map_cons, List.sum_cons, mul_add] using
      add_le_add hSegment hRest

/-- An upper bound on the instantaneous UV Index gives an upper bound on dose. -/
theorem dose_le_of_index_bounded (p : Profile) {maxIndex : Rat}
    (h : p.IndexBoundedBy maxIndex) :
    p.doseJPerM2 ≤ (3 / 2 : Rat) * maxIndex * p.durationMinutes := by
  rw [doseJPerM2, mul_assoc]
  exact mul_le_mul_of_nonneg_left (p.doseUVIMinutes_le h) (by norm_num)

/-- For a fixed duration and UV Index ceiling, the bound is attained by keeping
the index at the ceiling for the entire duration. -/
theorem universal_cap_iff {minutes maxIndex cap : Rat}
    (hMinutes : 0 ≤ minutes) (hIndex : 0 ≤ maxIndex) :
    (∀ p : Profile, p.durationMinutes = minutes → p.IndexBoundedBy maxIndex →
      p.doseJPerM2 ≤ cap) ↔ (3 / 2 : Rat) * maxIndex * minutes ≤ cap := by
  constructor
  · intro h
    have hConstant : (constant minutes maxIndex hMinutes hIndex).IndexBoundedBy maxIndex := by
      intro s hs
      simp [constant] at hs
      subst s
      exact le_rfl
    simpa using h (constant minutes maxIndex hMinutes hIndex) (by simp) hConstant
  · intro h p hDuration hBound
    exact (p.dose_le_of_index_bounded hBound).trans (hDuration ▸ h)

/-- With no bound on UV Index, any nonnegative rational dose is attainable at
any fixed positive duration in this model. -/
theorem exists_dose_eq {minutes dose : Rat} (hMinutes : 0 < minutes) (hDose : 0 ≤ dose) :
    ∃ p : Profile, p.durationMinutes = minutes ∧ p.doseJPerM2 = dose := by
  have hScale : 0 < (3 / 2 : Rat) * minutes := mul_pos (by norm_num) hMinutes
  let uvIndex := dose / ((3 / 2 : Rat) * minutes)
  refine ⟨constant minutes uvIndex hMinutes.le (div_nonneg hDose hScale.le), by simp, ?_⟩
  rw [doseJPerM2_constant]
  calc
    (3 / 2 : Rat) * uvIndex * minutes = uvIndex * ((3 / 2 : Rat) * minutes) := by ac_rfl
    _ = dose := div_mul_cancel₀ _ hScale.ne'

theorem equal_duration_different_dose {minutes : Rat} (hMinutes : 0 < minutes) :
    ∃ p q : Profile, p.durationMinutes = minutes ∧ q.durationMinutes = minutes ∧
      p.doseJPerM2 ≠ q.doseJPerM2 := by
  obtain ⟨p, hpTime, hpDose⟩ := exists_dose_eq hMinutes (show (0 : Rat) ≤ 0 from le_rfl)
  obtain ⟨q, hqTime, hqDose⟩ := exists_dose_eq hMinutes (show (0 : Rat) ≤ 1 by norm_num)
  exact ⟨p, q, hpTime, hqTime, by rw [hpDose, hqDose]; norm_num⟩

theorem exists_dose_above_cap {minutes : Rat} (hMinutes : 0 < minutes) (cap : Rat) :
    ∃ p : Profile, p.durationMinutes = minutes ∧ cap < p.doseJPerM2 := by
  obtain ⟨p, hpTime, hpDose⟩ := exists_dose_eq hMinutes
    (add_nonneg (le_max_right cap 0) (show (0 : Rat) ≤ 1 by norm_num))
  refine ⟨p, hpTime, ?_⟩
  rw [hpDose]
  exact (le_max_left cap 0).trans_lt (lt_add_of_pos_right _ (by norm_num))

/-- Two arithmetic examples with two minutes at constant UV Index 1 and 3. -/
theorem two_minute_example :
    ∃ p q : Profile, p.durationMinutes = 2 ∧ q.durationMinutes = 2 ∧
      p.doseJPerM2 = 3 ∧ q.doseJPerM2 = 9 := by
  refine ⟨constant 2 1 (by norm_num) (by norm_num), constant 2 3 (by norm_num) (by norm_num), ?_⟩
  norm_num

theorem constantDose_correct (minutes index : Rat) (hm : 0 ≤ minutes) (hi : 0 ≤ index) :
    constantDose minutes index = (constant minutes index hm hi).doseJPerM2 := by
  rw [doseJPerM2_constant]
  rfl

end Profile
end NutriForm.UV
