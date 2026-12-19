module
public import NutriForm.Insulin.Matrix
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Matrix

theorem transfer_conserves (s : Compartments) (delivery uptake : Rat) :
    (transfer s delivery uptake).1 + (transfer s delivery uptake).2.total = s.total := by
  simp only [transfer, Compartments.total]
  ring

theorem run_conserves (delivery : List Rat) (s : Compartments) (uptake : Rat) :
    (run uptake s delivery).bins.sum + (run uptake s delivery).residual = s.total := by
  induction delivery generalizing s with
  | nil => simp [run, Absorption.residual]
  | cons d rest ih =>
    let step := transfer s d uptake
    change step.1 + (run uptake step.2 rest).bins.sum +
      (run uptake step.2 rest).residual = s.total
    rw [add_assoc, ih]
    exact transfer_conserves s d uptake

theorem absorbWith_conserves (scenario : Sensitivity) (p : Processing) (grams : Rat) :
    (absorbWith scenario p grams).bins.sum + (absorbWith scenario p grams).residual =
      max 0 grams := by
  unfold absorbWith
  rw [run_conserves]
  simp [Compartments.total]

theorem absorb_conserves (p : Processing) (grams : Rat) (h : 0 ≤ grams) :
    (absorb p grams).bins.sum + (absorb p grams).residual = grams := by
  simpa [absorb, max_eq_right h] using absorbWith_conserves {} p grams

theorem transfer_nonnegative {s : Compartments} (hs : 0 ≤ s.stomach)
    (hi : 0 ≤ s.intestine) (delivery uptake : Rat) :
    0 ≤ (transfer s delivery uptake).1 ∧
    0 ≤ (transfer s delivery uptake).2.stomach ∧
    0 ≤ (transfer s delivery uptake).2.intestine := by
  let released := min s.stomach (max 0 delivery)
  let available := s.intestine + released
  have hr : 0 ≤ released := le_min hs (le_max_left ..)
  have ha : 0 ≤ available := add_nonneg hi hr
  have hu : 0 ≤ clipUnit uptake := le_min (by decide) (le_max_left ..)
  have hsupply : available * clipUnit uptake ≤ available := by
    simpa [clipUnit] using mul_le_mul_of_nonneg_left (min_le_left (1 : Rat) (max 0 uptake)) ha
  change 0 ≤ available * clipUnit uptake ∧ 0 ≤ s.stomach - released ∧
    0 ≤ available - available * clipUnit uptake
  exact ⟨mul_nonneg ha hu, sub_nonneg.mpr (min_le_left ..), sub_nonneg.mpr hsupply⟩

theorem run_nonnegative (delivery : List Rat) (uptake : Rat)
    {s : Compartments} (hs : 0 ≤ s.stomach) (hi : 0 ≤ s.intestine) :
    (∀ g ∈ (run uptake s delivery).bins, 0 ≤ g) ∧
    0 ≤ (run uptake s delivery).remaining.stomach ∧
    0 ≤ (run uptake s delivery).remaining.intestine := by
  induction delivery generalizing s with
  | nil => simp [run, hs, hi]
  | cons d rest ih =>
    let step := transfer s d uptake
    obtain ⟨hbin, hstomach, hintestine⟩ := transfer_nonnegative hs hi d uptake
    obtain ⟨htail, hsend, hiend⟩ := ih hstomach hintestine
    refine ⟨?_, hsend, hiend⟩
    intro g hg
    change g ∈ step.1 :: (run uptake step.2 rest).bins at hg
    rcases List.mem_cons.mp hg with h | h
    · simpa [h] using hbin
    · exact htail g h

theorem absorbWith_nonnegative (scenario : Sensitivity) (p : Processing) (grams : Rat) :
    (∀ g ∈ (absorbWith scenario p grams).bins, 0 ≤ g) ∧
    0 ≤ (absorbWith scenario p grams).remaining.stomach ∧
    0 ≤ (absorbWith scenario p grams).remaining.intestine := by
  unfold absorbWith
  exact run_nonnegative _ _ (le_max_left ..) (show (0 : Rat) ≤ 0 from le_rfl)

theorem run_length (delivery : List Rat) (uptake : Rat) (s : Compartments) :
    (run uptake s delivery).bins.length = delivery.length := by
  induction delivery generalizing s with
  | nil => rfl
  | cons d rest ih => simp [run, ih]

theorem absorbWith_length (scenario : Sensitivity) (p : Processing) (grams : Rat) :
    (absorbWith scenario p grams).bins.length = 4 := by
  simp [absorbWith, run_length]

example : gastricDelivered 65 65 = 1/2 ∧ gastricDelivered 41 41 = 1/2 ∧
    gastricDelivered 38 38 = 1/2 := by decide +kernel

example : (absorb wholeOrange 25).bins.headD 0 < (absorb blendedOrange 25).bins.headD 0 ∧
    (absorb blendedOrange 25).bins.headD 0 < (absorb strainedOrangeJuice 25).bins.headD 0 :=
  by decide +kernel

example : absorb pulpOrangeJuice 25 = absorb pulpFreeOrangeJuice 25 ∧
    absorb pulpFreeOrangeJuice 25 = absorb industrialOrangeJuice 25 ∧
    absorb industrialOrangeJuice 25 = absorb reconstitutedOrangeJuice 25 :=
  by decide +kernel

example : absorb pilotOrangeJuice 25 = absorb glucoseDrink 25 ∧
    absorb glucoseDrink 25 = absorb hfcsDrink 25 ∧
    absorb glucoseDrink 25 = absorb sucroseDrink 25 := by decide +kernel

example : (absorb pomaceOrangeJuice 25).remaining.stomach =
      (absorb calibrationOrangeJuice 25).remaining.stomach ∧
    (absorb calibrationOrangeJuice 25).remaining.intestine <
      (absorb pomaceOrangeJuice 25).remaining.intestine := by decide +kernel

example : (absorbWith { fiberPerGram := 1/20, hesperidinPer100Mg := 1/10 }
      highPressureOrangeJuice 25).bins.headD 0 <
    (absorb highPressureOrangeJuice 25).bins.headD 0 := by decide +kernel

example : (absorbWith { hesperidinPer100Mg := 1/10 } pilotOrangeJuice 25).bins =
    (absorb pilotOrangeJuice 25).bins ∧
    pilotOrangeJuice.hesperidinMg ≠ some 0 := by decide +kernel

example : (absorb wholeOrange (-1)).bins = [0, 0, 0, 0] ∧
    (absorb wholeOrange (-1)).residual = 0 := by decide +kernel

example : trainWhole.predict absorb = trainWhole.observed ∧
    trainPomace.predict absorb = trainPomace.observed := by decide +kernel

example : guzmanHoldout.map (fun row => row.predict absorb) = [-10, -9] ∧
    mae guzmanHoldout absorb = 1 ∧ mae guzmanHoldout (fun _ => noMatrix) = 19/2 :=
  by decide +kernel

example : mae [huangHoldout] absorb < mae [huangHoldout] (fun _ => noMatrix) ∧
    hppHoldout.predict absorb = 0 ∧ mae [hppHoldout] absorb = 78/10 := by decide +kernel

end NutriForm.Insulin.Matrix
