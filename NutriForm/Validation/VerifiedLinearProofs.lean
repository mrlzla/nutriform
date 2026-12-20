module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Validation.RidgeProofs

public section
namespace NutriForm.Validation.VerifiedLinear

/-- A successful check returns the original fitted coefficients, with a certificate for
    the same design, response, mean-one weights, and penalty. -/
theorem fit_sound {rows ridge coefficients} (h : fit rows ridge = some coefficients) :
    ProcessingCohort.linear rows ridge = some coefficients ∧
      ∃ c : Regression.Certificate coefficients.size,
        Regression.ridgeAccurate (rows.map (·.x)) (rows.map (·.y)) (normalizedWeights rows)
          ridge coefficients c := by
  simp only [fit, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_, hFit, certificate, hCertificate, rfl⟩ := h
  exact ⟨hFit, certificate, Regression.verifyRidge_sound hCertificate⟩

end NutriForm.Validation.VerifiedLinear
