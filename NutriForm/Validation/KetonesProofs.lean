module

public import NutriForm.Validation.Ketones
public import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Ketones

theorem step_energy_conserved (p : Pools) (r : Requests) :
    (step p r).pools.total + (step p r).ketoneOxidationKcal +
      (step p r).ketoneExcretionKcal + (step p r).conversionLossKcal = p.total := by
  simp only [step, Pools.total]
  ring

private theorem bound_nonnegative {limit : Rat} (h : 0 ≤ limit) (request : Rat) :
    0 ≤ bound limit request :=
  le_min h (le_max_left _ _)

private theorem bound_le (limit request : Rat) : bound limit request ≤ limit :=
  min_le_left _ _

theorem step_nonnegative (p : Pools) (r : Requests) (hp : p.valid) :
    (step p r).pools.valid ∧ 0 ≤ (step p r).ketoneOxidationKcal ∧
      0 ≤ (step p r).ketoneExcretionKcal ∧ 0 ≤ (step p r).conversionLossKcal := by
  obtain ⟨hf, hp, hk, hg⟩ := hp
  let lipidDebit := bound p.fattyAcidKcal r.fattyAcidToKetonesKcal
  let precursorDebit := bound p.precursorsKcal r.precursorToGlucoseKcal
  let ketoneCredit := lipidDebit * bound 1 r.ketoneYield
  let glucoseCredit := precursorDebit * bound 1 r.glucoseYield
  let available := p.ketonesKcal + ketoneCredit
  let oxidized := bound available r.ketoneOxidationKcal
  let excreted := bound (available - oxidized) r.ketoneExcretionKcal
  have hnL : 0 ≤ lipidDebit := bound_nonnegative hf _
  have hnP : 0 ≤ precursorDebit := bound_nonnegative hp _
  have hnK : 0 ≤ ketoneCredit := mul_nonneg hnL (bound_nonnegative zero_le_one _)
  have hnG : 0 ≤ glucoseCredit := mul_nonneg hnP (bound_nonnegative zero_le_one _)
  have hnA : 0 ≤ available := add_nonneg hk hnK
  have afterOx : 0 ≤ available - oxidized := sub_nonneg.mpr (bound_le _ _)
  have ketoneYieldLe : ketoneCredit ≤ lipidDebit := mul_le_of_le_one_right hnL (bound_le _ _)
  have glucoseYieldLe : glucoseCredit ≤ precursorDebit :=
    mul_le_of_le_one_right hnP (bound_le _ _)
  change (0 ≤ p.fattyAcidKcal - lipidDebit ∧ 0 ≤ p.precursorsKcal - precursorDebit ∧
      0 ≤ available - oxidized - excreted ∧ 0 ≤ p.glucoseKcal + glucoseCredit) ∧
    0 ≤ oxidized ∧ 0 ≤ excreted ∧
    0 ≤ (lipidDebit - ketoneCredit) + (precursorDebit - glucoseCredit)
  exact ⟨⟨sub_nonneg.mpr (bound_le _ _), sub_nonneg.mpr (bound_le _ _),
    sub_nonneg.mpr (bound_le _ _), add_nonneg hg hnG⟩,
    bound_nonnegative hnA _, bound_nonnegative afterOx _,
    add_nonneg (sub_nonneg.mpr ketoneYieldLe) (sub_nonneg.mpr glucoseYieldLe)⟩

theorem bhb_bounded (carbohydrateG energyKcal : Rat) :
    (forecast carbohydrateG energyKcal).bhbLowMmolL ≤
      (forecast carbohydrateG energyKcal).bhbMmolL ∧
    (forecast carbohydrateG energyKcal).bhbMmolL ≤
      (forecast carbohydrateG energyKcal).bhbHighMmolL :=
  ⟨min_le_left _ _, le_max_left _ _⟩

end NutriForm.Insulin.Ketones

namespace NutriForm.Validation.Ketones

theorem suites_valid : suites.all Benchmark.Suite.valid = true := by decide +kernel

end NutriForm.Validation.Ketones
