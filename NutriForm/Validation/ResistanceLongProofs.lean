module
public import NutriForm.Validation.ResistanceLong

public section

namespace NutriForm.Validation.ResistanceLong

/-- Both hypothetical completions are positive definite by the leading principal
minors, and their standardized peak coefficients have opposite signs. -/
theorem marginalCorrelationsAllowBothCoefficientSigns :
    (0 < (1000000 : Int) - 500 ^ 2 ∧
      0 < correlationDeterminant 500 ∧ peakCoefficientNumerator 500 < 0) ∧
    (0 < (1000000 : Int) - 950 ^ 2 ∧
      0 < correlationDeterminant 950 ∧ 0 < peakCoefficientNumerator 950) := by
  decide +kernel

end NutriForm.Validation.ResistanceLong
