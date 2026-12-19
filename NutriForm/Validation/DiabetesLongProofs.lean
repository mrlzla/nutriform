module
public import NutriForm.Validation.DiabetesLong

public section
namespace NutriForm.Validation.DiabetesLong

theorem cohort_totals :
    sanAntonio.overall.people = 1301 ∧ sanAntonio.overall.cases = 65 ∧
    botnia.overall.people = 1110 ∧ botnia.overall.cases = 27 := by
  decide +kernel

theorem frozen_predictions :
    thresholdForecast.low = 32/1084 ∧ thresholdForecast.high = 33/217 ∧
    pooledForecast.low = 65/1301 ∧ pooledForecast.high = 65/1301 := by
  decide +kernel

theorem botnia_threshold_orders_observed_risk :
    botnia.low.risk < botnia.high.risk := by
  decide +kernel

theorem botnia_predictions_overestimate_both_strata :
    botnia.low.risk < thresholdForecast.low ∧ botnia.high.risk < thresholdForecast.high := by
  decide +kernel

theorem botnia_threshold_brier_improvement :
    (4/10000 : Rat) < brier pooledForecast botnia - brier thresholdForecast botnia ∧
    brier pooledForecast botnia - brier thresholdForecast botnia < (5/10000 : Rat) := by
  decide +kernel

theorem botnia_marginal_auroc_difference :
    botniaHourAUROC - botniaGlucoseIAUCAUROC = 25/1000 := by
  decide +kernel

end NutriForm.Validation.DiabetesLong
