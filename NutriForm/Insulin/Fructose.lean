module

public import NutriForm.Numbers

/-! Acute routing of absorbed fructose carbon. Study endpoints, sources and
assumptions are described in docs/FRUCTOSE.md. -/
@[expose] public section
namespace NutriForm.Insulin.Fructose

namespace Tracer

/-- Six-hour systemic appearance of fructose-derived glucose, expressed
as a fraction of the oral fructose dose. Dose is the group-mean serving. -/
structure GlucoseObservation where
  label : String
  dose : Rat
  fraction : Rat
  deriving Repr

-- Theytaz et al. (2014), abstract, §2.2, Table 2 and §4.1.
def glucoseTraining : GlucoseObservation := ⟨"Theytaz Fr + G", (636/10) * (1/2), 19/100⟩

-- Francey et al. (2019), abstract, Methods and Results. The reported mean
-- fraction is the fit target. The separately reported 4.4 g is rounded.
def escapeDose : Rat := 304/10
def escapeFraction : Rat := 145/1000

-- Theytaz, abstract and Table 2. Delarue et al. (1993), pp. 338–339 and 342.
def glucoseTests : List GlucoseObservation :=
  [⟨"Theytaz Fr", (637/10) * (1/2), 265/1000⟩,
   ⟨"Delarue 0.5 g/kg", (598/10) * (1/2), 54/100⟩,
   ⟨"Delarue 1 g/kg", 598/10, 507/1000⟩]

end Tracer

/-- Fructose carbon assigned to each route, in grams of carbohydrate equivalent.
The first five fields partition the input. The first-pass annotations overlap
that partition. -/
structure Fate where
  /-- Released for systemic glucose appearance. -/
  glucose : Rat
  /-- Carbon routed to hepatic glycogen. -/
  glycogen : Rat
  /-- Carbon routed to lactate production. -/
  lactate : Rat
  /-- Fructose carbon routed to newly synthesized fatty acids. -/
  lipid : Rat
  /-- Unconverted systemic fructose and unmodeled captured carbon. -/
  other : Rat
  /-- First-pass splanchnic capture, combining intestinal and hepatic handling. -/
  firstPass : Rat
  /-- Unconverted fructose escaping first-pass capture. Included in `other`. -/
  systemicFructose : Rat
  deriving Repr, DecidableEq

def Fate.modeled (fate : Fate) : Rat :=
  fate.glucose + fate.glycogen + fate.lactate + fate.lipid

def Fate.total (fate : Fate) : Rat := fate.modeled + fate.other

def Fate.unmodeledCaptured (fate : Fate) : Rat := fate.other - fate.systemicFructose

-- Shares of absorbed input. These three pathway allocations are assumptions.
def glycogenShare : Rat := 15/100
def lactateShare : Rat := 20/100
def lipidShare : Rat := 5/1000

/-- Route the grams of fructose arriving for absorption and first-pass handling
from one serving. Calibrate glucose from the six-hour mixed-meal tracer
fraction and assume its dose was absorbed. Use a constant fractional split
around the study servings. Negative inputs fail. -/
def route (grams : Rat) : Option Fate :=
  if 0 ≤ grams then
    let systemicFructose := Tracer.escapeFraction * grams
    let firstPass := grams - systemicFructose
    let glucose := Tracer.glucoseTraining.fraction * grams
    let glycogen := glycogenShare * grams
    let lactate := lactateShare * grams
    let lipid := lipidShare * grams
    let other := systemicFructose + (firstPass - (glucose + glycogen + lactate + lipid))
    some ⟨glucose, glycogen, lactate, lipid, other, firstPass, systemicFructose⟩
  else none

namespace Tracer

/-- Model and all-as-glucose baseline on the same percent-of-dose endpoint. -/
structure Assessment where
  observedPct : Rat
  predictedPct : Rat
  baselinePct : Rat
  deriving Repr

def Assessment.error (x : Assessment) : Rat := (x.predictedPct - x.observedPct).abs
def Assessment.baselineError (x : Assessment) : Rat := (x.baselinePct - x.observedPct).abs

def assess (obs : GlucoseObservation) : Option Assessment := do
  guard (0 < obs.dose)
  let fate ← route obs.dose
  return ⟨100 * obs.fraction, 100 * fate.glucose / obs.dose, 100⟩

end Tracer

def summary : String := Id.run do
  let some fitted := Tracer.assess Tracer.glucoseTraining | return "Invalid glucose calibration"
  let some firstPassFit := route Tracer.escapeDose | return "Invalid first-pass calibration"
  let some tests := Tracer.glucoseTests.mapM Tracer.assess | return "Invalid fructose test dose"
  let fmt := CLI.IR.fmt
  let train := s!"6 h fructose-derived systemic glucose, percent of fructose dose\n" ++
    s!"{Tracer.glucoseTraining.label} calibration at {fmt Tracer.glucoseTraining.dose} g, " ++
    s!"observed {fmt fitted.observedPct}%, fitted {fmt fitted.predictedPct}%."
  let extraction :=
    s!"Francey 4 h first-pass calibration at {fmt Tracer.escapeDose} g, " ++
    s!"escape {fmt (100 * firstPassFit.systemicFructose / Tracer.escapeDose)}%, " ++
    s!"captured {fmt (100 * firstPassFit.firstPass / Tracer.escapeDose)}%."
  let lines := (Tracer.glucoseTests.zip tests).map fun (obs, x) =>
    s!"{obs.label} at {fmt obs.dose} g, observed {fmt x.observedPct}%, " ++
    s!"predicted {fmt x.predictedPct}%, all-as-glucose baseline {fmt x.baselinePct}%. " ++
    s!"Absolute errors {fmt x.error} and {fmt x.baselineError} percentage points."
  let mae := (tests.map Tracer.Assessment.error).sum / tests.length
  let baselineMae := (tests.map Tracer.Assessment.baselineError).sum / tests.length
  let errors :=
    s!"Mean absolute errors {fmt mae} and {fmt baselineMae} percentage points, model and baseline."
  return String.intercalate "\n" (train :: extraction :: lines ++ [errors])

end NutriForm.Insulin.Fructose
