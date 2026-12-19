module
public import NutriForm.Validation.CardioLong
public section

namespace NutriForm.Validation.CardioLong

theorem malmo_predicts_higher_risk : predictsHigherRisk = true := by decide +kernel

theorem opera_normal_glucose_totals :
    operaElevated.participants + operaLower.participants = 779 ∧
    operaElevated.events + operaLower.events = 157 := by decide +kernel

theorem opera_risk_ratio_eq : operaRiskRatio = 22295 / 17324 := by decide +kernel

theorem opera_risk_ratio_bounds : (128/100 : Rat) < operaRiskRatio ∧
    operaRiskRatio < (129/100 : Rat) := by decide +kernel

theorem held_out_direction_agrees : directionAgrees = true := by decide +kernel

theorem auc_adjusted_peak_effect_missing : aucAdjustedPeakEffect = none := rfl

end NutriForm.Validation.CardioLong
