module

public import NutriForm.Insulin.Cholesterol
public import NutriForm.Validation.Benchmark

@[expose] public section
namespace NutriForm.Validation.Cholesterol

open Insulin.Cholesterol

structure Contrast where
  study : String
  arm : String
  reference : FatEnergy
  candidate : FatEnergy
  relativeChangePct : Rat
  deriving Repr

def training : List Contrast :=
  [⟨"DIVAS", "MUFA vs SFA", Calibration.reference, Calibration.mufa,
      100 * (Calibration.mufaLdlRatio - 1)⟩,
   ⟨"DIVAS", "n-6 PUFA-rich vs SFA", Calibration.reference, Calibration.pufa,
      100 * (Calibration.pufaLdlRatio - 1)⟩]

def previousHoldouts : List Contrast :=
  [⟨"RISSCI-1", "Lower vs higher SFA", ⟨191/10, 111/10, 37/10⟩,
      ⟨89/10, 134/10, 111/10⟩, -100 * (50/338)⟩,
   ⟨"Mensink-Katan 1989", "MUFA-rich vs SFA", ⟨193/10, 115/10, 46/10⟩,
      ⟨129/10, 151/10, 79/10⟩, -179/10⟩,
   ⟨"Mensink-Katan 1989", "PUFA-rich vs SFA", ⟨193/10, 115/10, 46/10⟩,
      ⟨126/10, 108/10, 127/10⟩, -129/10⟩]

/-- Brassard 2017, Tables 1 and 3. Use ratio of reported arm means.
The cheese comparison is a separate food-matrix diagnostic. -/
def butter : FatEnergy := ⟨124/10,123/10,48/10⟩
def cheese : FatEnergy := ⟨126/10,125/10,48/10⟩
def butterLDL : Rat := 330/100
def cheeseLDL : Rat := 319/100
def brassard : List Contrast :=
  [⟨"Brassard 2017","MUFA vs butter",butter,⟨58/10,196/10,48/10⟩,100*((303/100)/butterLDL-1)⟩,
   ⟨"Brassard 2017","PUFA vs butter",butter,⟨58/10,126/10,115/10⟩,100*((284/100)/butterLDL-1)⟩]

def heldOut := previousHoldouts ++ brassard

/-- Through-origin least squares on the same DIVAS contrasts, pooling both
replacement fats into one effect per point of SFA removed. -/
def baselineSlope : Rat :=
  (training.map (fun x =>
    (x.candidate.saturated - x.reference.saturated) * x.relativeChangePct)).sum /
  (training.map (fun x =>
    (x.candidate.saturated - x.reference.saturated)^2)).sum

def row (x : Contrast) : Option Benchmark.Row := do
  let f ← forecast 100 x.reference x.candidate
  let base := 100 + baselineSlope * (x.reference.saturated - Calibration.reference.saturated)
  guard (base > 0)
  let baseline := 100 * baselineSlope * (x.candidate.saturated - x.reference.saturated) / base
  return ⟨x.study, x.arm, x.relativeChangePct, baseline, f.change, f.lowChange, f.highChange⟩

def suite : Benchmark.Suite :=
  ⟨"Cholesterol", "Relative fasting LDL-C change", "% of reference LDL-C",
   "Pooled saturated-fat displacement", "ApoB production/clearance proxy",
   (training.mapM row).getD [], (heldOut.mapM row).getD [],
   "DIVAS target diets and normalized changes calibrate LDL-C. A tracer trial anchors production. " ++
   "RISSCI-1 and Mensink–Katan use achieved fat shares. Brassard uses menu composition. Bounds scale the modeled effect ±25%."⟩

/-- Use only the direction because the two cohort reports use different
apoB contrasts. Zero on this scale denotes no association. -/
def hazardDirection (hr : Rat) : Rat :=
  if 1 < hr then 1 else if hr < 1 then -1 else 0

def ukBiobankMiHazard : Rat := 127/100
def copenhagenWomenMiHazard : Rat := 26/10
def copenhagenMenMiHazard : Rat := 24/10

def eventRow (study group : String) (hazard : Rat) : Benchmark.Row :=
  let prediction := hazardDirection ukBiobankMiHazard
  ⟨study, group, hazardDirection hazard, 0, prediction, prediction, prediction⟩

/-- Longitudinal association transfer for measured apoB. It uses no predicted
LDL-C changes, dietary covariates, or estimated event probabilities. -/
def eventSuite : Benchmark.Suite :=
  ⟨"Measured apoB and myocardial infarction", "Direction of adjusted hazard association",
   "sign of HR minus 1", "No association", "UK Biobank association direction",
   [eventRow "UK Biobank" "Clinically and lipid-adjusted" ukBiobankMiHazard],
   [eventRow "Copenhagen City Heart Study" "Women" copenhagenWomenMiHazard,
    eventRow "Copenhagen City Heart Study" "Men" copenhagenMenMiHazard],
   "Higher measured apoB. UK Biobank compares one SD; Copenhagen compares top versus " ++
   "bottom tertiles. The reported confidence intervals all exceed 1, giving point bounds " ++
   "on direction. Copenhagen strata share a study weight."⟩

def suites : List Benchmark.Suite := [suite, eventSuite]

def summary : String := Id.run do
  let some (_, s) := Benchmark.assess suite | return "Invalid cholesterol benchmark"
  let fmt := CLI.IR.fmt
  let rows := suite.test.map fun r =>
    s!"  {r.study}, {r.arm}: observed {fmt r.observed}%, modeled {fmt r.predicted}%, " ++
      s!"baseline {fmt r.baseline}%."
  let errors :=
    s!"Study-weighted MAE {fmt s.model} vs {fmt s.baseline} percentage points " ++
      s!"(model vs baseline), scenario bounds {fmt s.lower}–{fmt s.upper}. " ++
      s!"{s.conclusion}."
  let association :=
    s!"Measured apoB and incident MI: UK Biobank HR {fmt ukBiobankMiHazard} per SD. " ++
    s!"Copenhagen upper vs lower tertile HRs {fmt copenhagenWomenMiHazard} in women and " ++
    s!"{fmt copenhagenMenMiHazard} in men. The association direction transfers."
  return String.intercalate "\n" (["Relative fasting LDL-C change"] ++ rows ++ [errors, association])

end NutriForm.Validation.Cholesterol
