module
public import Std

/-! Aggregate external validation of a published 1-h OGTT threshold for incident type 2
diabetes. The published threshold is a fixed-time marker. The prediction target in the
benchmark is 7–8-year incidence among people with normal glucose tolerance at baseline. -/
@[expose] public section
namespace NutriForm.Validation.DiabetesLong

structure Count where
  people : Nat
  cases : Nat

def Count.risk (group : Count) : Rat := (group.cases : Rat) / group.people

structure Strata where
  low : Count
  high : Count

def Strata.overall (groups : Strata) : Count :=
  ⟨groups.low.people + groups.high.people, groups.low.cases + groups.high.cases⟩

/-- San Antonio Heart Study, Abdul-Ghani et al. (2008), normal-tolerance subgroup.
Use Table 1 for the denominators and Figure 1 for the events. -/
def sanAntonio : Strata := ⟨⟨1084, 32⟩, ⟨217, 33⟩⟩

/-- Botnia Study, Abdul-Ghani et al. (2009), Figure 1A. -/
def botnia : Strata := ⟨⟨934, 12⟩, ⟨176, 15⟩⟩

structure Risks where
  low : Rat
  high : Rat

def fitThreshold (groups : Strata) : Risks := ⟨groups.low.risk, groups.high.risk⟩

def fitPooled (groups : Strata) : Risks :=
  let risk := groups.overall.risk
  ⟨risk, risk⟩

def thresholdForecast : Risks := fitThreshold sanAntonio

def pooledForecast : Risks := fitPooled sanAntonio

def meanForecast (p : Risks) (groups : Strata) : Rat :=
  (p.low * groups.low.people + p.high * groups.high.people) / groups.overall.people

def Count.squaredLoss (group : Count) (p : Rat) : Rat :=
  group.cases * ((1 - p) * (1 - p)) + (group.people - group.cases) * (p * p)

def brier (p : Risks) (groups : Strata) : Rat :=
  (groups.low.squaredLoss p.low + groups.high.squaredLoss p.high) / groups.overall.people

/-- Botnia full cohort, Table 2. These are separate predictors of the same endpoint.
AUROC is the discrimination metric. Glucose iAUC is the glucose-time exposure input. -/
def botniaHourAUROC : Rat := 795/1000
def botniaGlucoseIAUCAUROC : Rat := 770/1000

def decimal (places : Nat) (x : Rat) : String :=
  let scale := 10 ^ places
  let rounded := (2 * x.num.natAbs * scale + x.den) / (2 * x.den)
  let fractional := ((toString (scale + rounded % scale)).drop 1).toString
  (if x < 0 then "-" else "") ++ s!"{rounded / scale}.{fractional}"

def percent (x : Rat) : String := decimal 2 (100 * x) ++ "%"

def summary : String :=
  "Incident type 2 diabetes (indirect longitudinal benchmark, 7–8 years):\n" ++
  "  San Antonio → held-out Botnia, normal glucose tolerance, 1-h OGTT 155 mg/dL.\n" ++
  s!"  Below threshold predicted {percent thresholdForecast.low}, observed {percent botnia.low.risk}. " ++
  s!"Above threshold predicted {percent thresholdForecast.high}, observed {percent botnia.high.risk}.\n" ++
  s!"  Botnia average predicted {percent (meanForecast thresholdForecast botnia)}, " ++
  s!"observed {percent botnia.overall.risk}. Brier {decimal 5 (brier thresholdForecast botnia)} " ++
  s!"vs {decimal 5 (brier pooledForecast botnia)} for the frozen pooled San Antonio risk.\n" ++
  s!"  Published Botnia full-cohort AUROC {decimal 3 botniaHourAUROC} for 1-h glucose " ++
  s!"and {decimal 3 botniaGlucoseIAUCAUROC} for 0–120 min glucose iAUC as separate predictors.\n" ++
  "  Independent prediction by actual peak at fixed glucose AUC remains undetermined."

end NutriForm.Validation.DiabetesLong
