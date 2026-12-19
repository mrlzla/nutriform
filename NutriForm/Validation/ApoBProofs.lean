module
public import NutriForm.Validation.ApoB
import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Ring
import Mathlib.Tactic.Linarith

public section
namespace NutriForm.Insulin.ApoB

theorem interval_nonnegative {a b : Reading} (ha : 0 ≤ a.mgDl)
    (hb : 0 ≤ b.mgDl) (ht : a.year ≤ b.year) : 0 ≤ interval a b :=
  div_nonneg (mul_nonneg (sub_nonneg.mpr ht) (add_nonneg hb ha)) (by decide)

theorem constant_exposure (a b c : Rat) :
    interval ⟨a,c⟩ ⟨b,c⟩ = (b-a)*c := by
  unfold interval
  ring

theorem interval_bounds {a b : Reading} (ht : a.year ≤ b.year) :
    (b.year-a.year)*min a.mgDl b.mgDl ≤ interval a b ∧
    interval a b ≤ (b.year-a.year)*max a.mgDl b.mgDl := by
  have lo : min a.mgDl b.mgDl ≤ (b.mgDl+a.mgDl)/2 := by
    linarith [min_le_left a.mgDl b.mgDl,min_le_right a.mgDl b.mgDl]
  have hi : (b.mgDl+a.mgDl)/2 ≤ max a.mgDl b.mgDl := by
    linarith [le_max_left a.mgDl b.mgDl,le_max_right a.mgDl b.mgDl]
  unfold interval
  rw [mul_div_assoc]
  exact ⟨mul_le_mul_of_nonneg_left lo (sub_nonneg.mpr ht),
    mul_le_mul_of_nonneg_left hi (sub_nonneg.mpr ht)⟩

theorem midpoint_split (a b : Reading) :
    let mid : Reading := ⟨(a.year+b.year)/2,(a.mgDl+b.mgDl)/2⟩
    interval a mid + interval mid b = interval a b := by
  simp only [interval]
  ring

theorem matching_last_values :
    (integrate [⟨20,80⟩,⟨40,80⟩]).map History.area = some 1600 ∧
    (integrate [⟨20,120⟩,⟨40,80⟩]).map History.area = some 2000 := by decide +kernel

theorem sustained_contrast (x years : Rat) (h : 0 ≤ x) (t : 0 < years) :
    gapArea x years 0 = some (x*years) := by
  simp [gapArea,guard,h,t,t.le]

end NutriForm.Insulin.ApoB

namespace NutriForm.Validation.ApoB

theorem cardia_events : (cardia.map Quartile.events).sum = 241 := by decide +kernel

theorem complete : (suites.map fun ss =>
    ss.map (fun s => (s.train.length,s.test.length))) = some [(4,3),(1,1)] := by
  decide +kernel

theorem no_extra_value_in_imaging :
    (Imaging.suite.bind Benchmark.assess).any
      (fun (_,s) => s.baseline < s.model) := by decide +kernel

end NutriForm.Validation.ApoB
