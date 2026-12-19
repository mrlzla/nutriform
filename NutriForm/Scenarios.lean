module

public import NutriForm.Library

@[expose] public section

namespace NutriForm

/-- Erythemally weighted exposure on a reference surface under constant UV Index.
A dose in J/m², with no individual safety criterion. -/
def UV.constantDose (minutes index : Rat) : Rat := 3 / 2 * index * minutes

namespace OutcomeTradeoff

def displayedLDL : Rat := Evidence.ketoLDL.estimate.value
def displayedTG : Rat := Evidence.ketoTG.estimate.value

structure Weights where
  ldl : Rat
  tg : Rat
  ldlPositive : 0 < ldl
  tgPositive : 0 < tg

def Weights.scoreContrast (w : Weights) (ldlDifference tgDifference : Rat) : Rat :=
  w.ldl * ldlDifference + w.tg * tgDifference

def Weights.displayedScoreContrast (w : Weights) : Rat := w.scoreContrast displayedLDL displayedTG

def Weights.weightedError (w : Weights) (ldlError tgError : Rat) : Rat :=
  w.ldl * ldlError + w.tg * tgError

def Weights.range (w : Weights) (ldlError tgError : Rat) : Interval :=
  let e := w.weightedError ldlError tgError
  ⟨w.displayedScoreContrast - e, w.displayedScoreContrast + e⟩

end OutcomeTradeoff
end NutriForm
