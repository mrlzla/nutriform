module
public import NutriForm.Validation.GlucoseSamples
public import NutriForm.Validation.DoseResponse
public import NutriForm.Validation.Calibration

@[expose] public section
namespace NutriForm.Validation.Jackknife
open GlucoseSamples HFCSInteraction DoseResponse

/-- Signed baseline-subtracted trapezoids in mmol·min/L. -/
def area (c : Curve) : Rat :=
  let interior : Rat := c.m15 + c.m30 + c.m45
  15/20 * (2*interior + c.m60 - 7*(c.baseline : Rat))

def mean (xs : List Participant) (select : Participant → Curve) : Rat :=
  (xs.map (area ∘ select)).sum / xs.length

def anchors (xs : List Participant) : List Rat :=
  [Participant.water,Participant.low,Participant.medium,Participant.high].map (mean xs)

/-- Each omission removes all four challenges for one person. -/
def refit (h : Holdout) (xs : List Participant) : Option Rat := do
  guard (!xs.isEmpty)
  let [w,a,b,c] := anchors xs | none
  let curve := interpolate w a b c
  guard (0 < curve mixedDose ∧ 0 < curve pureDose)
  return predictCurve curve Insulin.DoseResponse.absorbedFructose yau 1 true
    h.glucoseGrams h.fructoseGrams

structure Result where
  lower : Rat
  upper : Rat
  variance : Rat
  deriving Repr

def run (h : Holdout) : Option Result := do
  let n := leanCohort.length
  let ys ← (List.range n).mapM fun i => refit h (leanCohort.eraseIdx i)
  let first ← ys.head?
  let avg := ys.sum / n
  return ⟨ys.foldl min first,ys.foldl max first,
    ((n : Rat)-1)/n * (ys.map fun x => (x-avg)^2).sum⟩

def summary : Option String := do
  let rows ← DoseResponse.holdouts.mapM fun h => do
    let r ← run h
    let se := Calibration.Estimate.se ⟨0,r.variance⟩
    return s!"{h.label} | {CLI.IR.fmt r.lower} to {CLI.IR.fmt r.upper} | SE {CLI.IR.fmt se}"
  return String.intercalate "\n" (["Omit one of 12 glucose-curve participants and refit all four doses. HFCS forecast range and jackknife SE (mmol·min/L)."] ++ rows)

end NutriForm.Validation.Jackknife
