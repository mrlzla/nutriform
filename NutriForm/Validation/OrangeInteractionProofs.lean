module
public import NutriForm.Validation.OrangeInteraction
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.OrangeInteraction

theorem cancelsSharedSugarMainEffect (fit : Coefficients) (row : PeakPair)
    (baseline sugarSlope : Rat) :
    (baseline + sugarSlope * row.sugarGrams + predict fit row) -
      (baseline + sugarSlope * row.sugarGrams) = predict fit row := by
  ring

theorem trainingHoldoutDisjoint :
    ((training.map PeakPair.cohort).any fun c => (holdout.map PeakPair.cohort).contains c) =
      false := by decide +kernel

theorem additiveFullRank : additiveGramDet = 5/16 := by decide +kernel

theorem interactionFullRank : interactionDesignDet ≠ 0 := by decide +kernel

theorem refitMatches : refit 0 0 = some (additive,interaction) := by decide +kernel

/-- Adding both centered products gives duplicate columns on the training design. -/
theorem trainingProductAlias :
    training.map PeakPair.product = training.map PeakPair.matrixProduct := by decide +kernel

theorem holdoutProductsDiffer :
    holdout.map PeakPair.product ≠ holdout.map PeakPair.matrixProduct := by decide +kernel

theorem additiveNormalEquations :
    (training.map (fun r => r.juiceFraction * (predict additive r - r.observed))).sum = 0 ∧
    (training.map (fun r => r.marker * (predict additive r - r.observed))).sum = 0 := by
  decide +kernel

theorem interactionInterpolatesTraining :
    training.map (predict interaction) = training.map PeakPair.observed := by decide +kernel

theorem holdoutContrasts :
    holdout.map PeakPair.observed = [-23/10, -78/10] := by decide +kernel

theorem holdoutMAEOrdering :
    mae holdout matrixOnly < mae holdout additive ∧
    mae holdout additive < mae holdout interaction ∧
    mae holdout interaction < mae holdout markerOnly ∧
    mae holdout markerOnly < mae holdout noMatrix := by decide +kernel

end NutriForm.Validation.OrangeInteraction
