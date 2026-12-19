module
public import Std
@[expose] public section
namespace NutriForm.Validation.ResistanceLong

/-- Karnebeek et al., Table 4. Correlations of 12-month changes, in thousandths. -/
def peakHomaCorrelation : Int := -34
def aucHomaCorrelation : Int := -38

/-- Sign of the standardized peak coefficient is the sign of this numerator.
The missing peak–AUC correlation is also expressed in thousandths. -/
def peakCoefficientNumerator (peakAucCorrelation : Int) : Int :=
  1000 * peakHomaCorrelation - aucHomaCorrelation * peakAucCorrelation

/-- Determinant of the implied correlation matrix, scaled by 1000 cubed. -/
def correlationDeterminant (peakAucCorrelation : Int) : Int :=
  1000000000 + 2 * peakHomaCorrelation * aucHomaCorrelation * peakAucCorrelation -
    1000 * (peakHomaCorrelation ^ 2 + aucHomaCorrelation ^ 2 + peakAucCorrelation ^ 2)

def summary : String :=
  "Other insulin resistance studies do not supply joint peak and AUC predictions.\n" ++
  "Karnebeek et al. (2020), 12-month paired CGM, BMI z-score decrease subgroup (n=20). " ++
  "unadjusted change correlations of maximum and AUC with HOMA-IR were -0.034 and -0.038. " ++
  "TODAY (Arslanian et al., 2019): 6-48 month insulin sensitivity trends did not differ " ++
  "significantly by baseline OGTT shape in reported comparisons."

end NutriForm.Validation.ResistanceLong
