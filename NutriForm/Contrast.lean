module
public import NutriForm.Checker

@[expose] public section

namespace NutriForm

/-- All rates in g/day. Positive contrast favors the first arm for this endpoint. -/
structure FatLossReport where
  pmid : Nat
  doi : String
  locator : String
  carbRestricted : Rat
  fatRestricted : Rat
  deriving Repr

def FatLossReport.contrast (r : FatLossReport) : Rat :=
  r.carbRestricted - r.fatRestricted

/-- A stipulated bound on total discrepancy of the contrast, including rounding.
It is an input to a sensitivity analysis, never inferred from arm-level errors. -/
def FatLossReport.bounds (r : FatLossReport) (error : Rat) : Option Interval :=
  some ⟨r.contrast - error, r.contrast + error⟩

namespace Hall2015

/-- Draft transcription of the two rounded six-day intervention means.
Source: data/raw/pubmed/hall2015.pubmed.xml. No full-text review claimed. -/
def report : FatLossReport := {
  pmid := 26278052
  doi := "10.1016/j.cmet.2015.07.021"
  locator := "Abstract, sentence beginning 'Whereas carbohydrate restriction'"
  carbRestricted := 53
  fatRestricted := 89
}

/-- Is a nonnegative contrast forced, refuted or still possible? -/
def checkDirection (error : Rat) : Verdict := classify (report.bounds error) 0

end Hall2015
end NutriForm
