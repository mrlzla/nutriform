module
public import NutriForm.Validation.EstimateProofs
public import NutriForm.Validation.LesionUncertainty
import all NutriForm.Validation.LesionUncertainty

public section
namespace NutriForm.Validation.LesionUncertainty

/-- The probability and posterior SD refer to the fractional Bernoulli
    likelihood with one total weight per person in this starting state. -/
theorem fitRisk_sound {rows result} (h : fitRisk rows = some result) :
    let r := exactRisk rows
    0 ≤ r.1 ∧ r.1 ≤ 1 ∧
    ∃ p sd, Sensitivity.binary64 result.predictive = some p ∧
      Sensitivity.binary64 result.riskSD = some sd ∧
      |p-r.1| ≤ (1/10000000000 : Rat) ∧
      |(sd : ℝ)-Real.sqrt r.2| ≤ 1/10000000000 := by
  simp only [fitRisk,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨⟨⟩,hc,rfl⟩ := h
  simp only [checkRisk,bind,Option.bind_eq_some_iff] at hc
  generalize he : exactRisk rows = r at *
  rcases r with ⟨p,v⟩
  obtain ⟨_,hg,⟨⟩,hp,hd⟩ := hc
  obtain ⟨a,ha,pa⟩ := EstimateCheck.value_sound hp
  obtain ⟨b,hb,_,_,db⟩ := EstimateCheck.root_sound hd
  exact ⟨(EstimateCheck.passed hg).1,(EstimateCheck.passed hg).2,a,b,ha,hb,pa,db⟩

end NutriForm.Validation.LesionUncertainty
