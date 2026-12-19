module
public import Std

/-! Published cardiovascular outcomes. The calibration supplies a directional
prediction for a post-load glucose proxy. The independent OPERA counts score the
direction without fitting any coefficients to OPERA. -/

@[expose] public section
namespace NutriForm.Validation.CardioLong

/-- Ratio and 95% confidence limits in hundredths, as published. -/
structure ReportedRatio where
  estimate : Nat
  lower : Nat
  upper : Nat

/-- Pareek et al., doi:10.2337/dc17-1351. Adjusted HR for incident MI or fatal
ischemic heart disease within normal glucose tolerance, at one-hour OGTT glucose
≥8.6 mmol/L versus lower. The cohort had 4,867 men and up to 39 years of follow-up. -/
def malmoHazardRatio : ReportedRatio := ⟨124, 110, 139⟩

/-- The fixed threshold in tenths of a mmol/L. -/
def threshold : Nat := 86

/-- Direction across the fixed threshold inferred solely from Malmö. -/
def predictsHigherRisk : Bool := malmoHazardRatio.estimate > 100

structure EventGroup where
  events : Nat
  participants : Nat

/-- Saunajoki et al., doi:10.1080/07853890.2021.1902557, Table 4. Both groups
had fasting glucose <6.1 and two-hour glucose <7.8 mmol/L.
Combines the 8.6–11.5 and ≥11.6 columns into the fixed elevated category. -/
def operaElevated : EventGroup := ⟨33 + 2, 129 + 13⟩
def operaLower : EventGroup := ⟨122, 637⟩

def operaRiskRatio : Rat :=
  (operaElevated.events * operaLower.participants : Nat) /
    (operaLower.events * operaElevated.participants : Nat)

def directionAgrees : Bool := (operaRiskRatio > 1) == predictsHigherRisk

/-- Approximate Katz log-risk-ratio interval from the four Table 4 counts.
The observed event proportions do not model censoring or competing death. -/
def operaRiskRatioInterval : Float × Float :=
  let elevatedRisk := operaElevated.events.toFloat / operaElevated.participants.toFloat
  let lowerRisk := operaLower.events.toFloat / operaLower.participants.toFloat
  let logRatio := Float.log (elevatedRisk / lowerRisk)
  let se := Float.sqrt
    (1 / operaElevated.events.toFloat - 1 / operaElevated.participants.toFloat +
     1 / operaLower.events.toFloat - 1 / operaLower.participants.toFloat)
  (Float.exp (logRatio - 1.96 * se), Float.exp (logRatio + 1.96 * se))

/-- The two publications do not provide an effect estimate jointly adjusted for
same-window glucose-time AUC. Lack of an estimate leaves the question untested. -/
def aucAdjustedPeakEffect : Option ReportedRatio := none

def summary : String :=
  let (lower, upper) := operaRiskRatioInterval
  s!"Cardiovascular events, longitudinal OGTT proxy (threshold {threshold / 10}.{threshold % 10} mmol/L)\n" ++
  s!"  Malmö adjustment gave HR {malmoHazardRatio.estimate.toFloat / 100} " ++
  s!"(95% CI {malmoHazardRatio.lower.toFloat / 100}–{malmoHazardRatio.upper.toFloat / 100}) " ++
  "for incident MI or fatal ischemic heart disease.\n" ++
  s!"  Held-out OPERA composite (CHD or stroke): {operaElevated.events}/{operaElevated.participants} " ++
  s!"vs {operaLower.events}/{operaLower.participants}. " ++
  s!"Crude RR {operaRiskRatio.num.toFloat / operaRiskRatio.den.toFloat} (95% CI {lower}–{upper}).\n" ++
  s!"  Direction agrees with Malmö: {directionAgrees}. Peak adjusted for glucose-time AUC: untested."

end NutriForm.Validation.CardioLong
