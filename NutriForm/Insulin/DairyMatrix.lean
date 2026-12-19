module
public import Std

/-! Empirical short-term LDL-C contrast for replacing butter fat with an
equal dose of hard-cheese fat. The fit concerns food form, with intestinal
absorption among the candidate mechanisms. -/
@[expose] public section
namespace NutriForm.Insulin.DairyMatrix

structure CalibrationContrast where
  fatGPerDay : Rat
  ldlDifference : Rat
  deriving Repr

/-- Biong 2004 cheese minus butter plus casein, using the reference menu. -/
def biong : CalibrationContrast := ⟨42, -22 / 100⟩

/-- Nestel 2005 difference in full-cohort postperiod medians. -/
def nestel : CalibrationContrast := ⟨40, -20 / 100⟩

/-- Equal-study average of observed differences per g/day of dairy fat. -/
def slope : Rat :=
  (biong.ldlDifference / biong.fatGPerDay + nestel.ldlDifference / nestel.fatGPerDay) / 2

structure Forecast where
  center : Rat
  low : Rat
  high : Rat
  deriving Repr, DecidableEq

/-- Cheese minus butter, in mmol/L LDL-C. The scenario interval runs from
twice the fitted response to no response. Doses away from the trial menus
are model extrapolations within the supported input domain. -/
def forecast (matchedDairyFatGPerDay : Rat) : Option Forecast := do
  guard (0 ≤ matchedDairyFatGPerDay && matchedDairyFatGPerDay ≤ 50)
  let center := slope * matchedDairyFatGPerDay
  return ⟨center, 2 * center, 0⟩

end NutriForm.Insulin.DairyMatrix
