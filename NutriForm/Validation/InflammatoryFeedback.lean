module
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Benchmark

/-! Keep the repeated-measure panel, percentage changes in trial means and
    gut assays on distinct scales. These models do not identify mediation. -/
@[expose] public section
namespace NutriForm.Validation.InflammatoryFeedback
open Benchmark

structure State where
  crpZ : Rat
  homaZ : Rat
  deriving Repr, DecidableEq

structure Panel where
  persistence : State
  fromHoma : Rat
  fromCRP : Rat
  deriving Repr, DecidableEq

/-- Two simultaneous regressions on standardized baseline log markers.
    Solve the two-by-two normal equations for each follow-up marker. -/
def estimate (r : Rat) (followCRP followHoma : State) : Option Panel := do
  let den := 1-r*r
  guard (den > 0)
  let solve := fun (y : State) =>
    State.mk ((y.crpZ-r*y.homaZ)/den) ((y.homaZ-r*y.crpZ)/den)
  let c := solve followCRP
  let h := solve followHoma
  let explained := fun (a b : State) => a.crpZ*b.crpZ+a.homaZ*b.homaZ
  guard (explained c followCRP ≤ 1 && explained h followHoma ≤ 1)
  return ⟨⟨c.crpZ,h.homaZ⟩,c.homaZ,h.crpZ⟩

/-- Adjusted correlations in the total-sample block of Bogalusa Table 2. -/
def bogalusa := estimate 0.102 ⟨0.473,0.053⟩ ⟨0.147,0.418⟩

/-- One observed study interval, approximately 6.8 years. Each path
    reads only the opening state. No conversion to a daily hazard. -/
def advance (b : Panel) (s : State) : State :=
  ⟨b.persistence.crpZ*s.crpZ + b.fromHoma*s.homaZ,
   b.persistence.homaZ*s.homaZ + b.fromCRP*s.crpZ⟩

def row (id arm : String) (actual ref y : Rat) : Row := ⟨id,arm,actual,ref,y,y,y⟩

def lag (b : Panel) (symmetric : Bool) : Suite :=
  let make := fun id forward reverse =>
    let base := if symmetric then (b.fromCRP + b.fromHoma)/2 else 0
    [row id "CRP to HOMA-IR" forward base b.fromCRP,
     row id "HOMA-IR to CRP" reverse base b.fromHoma]
  ⟨if symmetric then "Cross-lag vs shared effect" else "Cross-lag vs zero",
   "Standardized cross-lag paths","standardized coefficient",
   if symmetric then "Common slope" else "No cross-lag", "Separate directions",
   make "Bogalusa" 0.105 0.005, make "mPRIME" 0.17 0.13,
   "Published path coefficients, not individual outcomes. Different adjustment and follow-up. Both paths share the same individuals."⟩

/-- Relative changes in contemporaneous measurements. Each calibration
    uses one origin-constrained slope. A missing exposure stays missing. -/
structure Change where
  signal : Rat
  response : Rat
  deriving Repr

def scaled (fit : Change) (signal : Option Rat) : Option Rat := do
  guard (fit.signal != 0 && fit.signal ≥ -100 && fit.response ≥ -100)
  let x ← signal
  guard (x ≥ -100)
  return max (-100) (fit.response*x/fit.signal)

def pct (x y : Rat) := 100*(y/x-1)

/-- Dvořáková-Lorenzová, nine weeks. CALERIE Table 1 at six months. -/
def visceralFit : Change := ⟨-18,-30⟩
def weightFit : Change := ⟨-7.7,-30⟩

def visceral (weightControl : Bool) : Option Suite := do
  let make := fun (id arm : String) (vat wt crp : Rat) => do
    let control ← scaled weightFit wt
    return row id arm crp (if weightControl then control else 0) (← scaled visceralFit vat)
  return ⟨if weightControl then "Visceral fat vs weight" else "Visceral fat vs zero",
    "Relative hsCRP change","percentage points",
    if weightControl then "Measured weight change" else "No change","Measured visceral fat change",
    [← make "Lorenzova 2006" "exercise and diet" (-18) (-7.7) (-30)],
    [← make "CALERIE Pennington" "control" (-2) (-1) (-27),
     ← make "CALERIE Pennington" "restriction" (-28) (-10) 29,
     ← make "CALERIE Pennington" "restriction and exercise" (-27) (-10) (-27)],
    "Concurrent trial averages, different baseline CRP and visceral imaging summaries. Low initial CRP, large uncertainty."⟩

/-- The measured urinary lactulose/mannitol ratio and blood LPS-binding
    protein are distinct. These summaries will not identify a causal pathway. -/
def barrierFit : Change := ⟨pct 0.026 0.022,pct 23.21 19.98⟩

def barrier : Option Suite := do
  let make := fun (label : String) (lactulose mannitol lbp : Rat) => do
    let x := pct (0.26/12.35) (lactulose/mannitol)
    return row "Ott 2017" label (pct 27.3 lbp) 0 (← scaled barrierFit x)
  return ⟨"Permeability and LBP", "Relative LPS-binding protein change","percentage points",
   "No change","Lactulose/mannitol change",
   [row "WTP diet" "week 9" barrierFit.response 0 barrierFit.response],
   [← make "day 28" 0.15 9.30 25.8,← make "two weeks after" 0.32 14.66 28.0],
   "Diagnostic only. Published median L/M transfers to ratios of mean sugar recoveries. Assay denominators and samples differ."⟩

/-- Use a separate measured LPS signal, never LBP or the sugar ratio.
    Inulin study reports changes as percentages versus maltodextrin. -/
def lpsFit : Change := ⟨-27.9,-39.5⟩

def endotoxin : Option Suite := do
  let make := fun (label : String) (l0 l1 h0 h1 : Rat) => do
    let signal := pct l0 l1 - pct 10.73 11.0
    let y := pct h0 h1 - pct 6.92 6.94
    return row "Szulinska 2018" label y signal (← scaled lpsFit signal)
  return ⟨"LPS and HOMA", "Relative HOMA-IR change versus control","percentage points",
   "Same change as LPS","Inulin response slope",
   [row "Dehghan 2014" "inulin" lpsFit.response lpsFit.signal lpsFit.response],
   [← make "high dose" 13.01 10.39 8.69 6.32, ← make "low dose" 12.28 11.95 6.49 5.50],
   "Concurrent changes. Inulin abstract percentages compared with reconstructed active minus placebo changes. Different populations and assays."⟩

def suites : Option (List Suite) := do
  let b ← bogalusa
  let ss := [lag b false, lag b true, ← visceral false, ← visceral true, ← barrier, ← endotoxin]
  guard (ss.all Suite.valid)
  return ss

#guard (estimate 1 ⟨1,1⟩ ⟨1,1⟩).isNone
#guard (estimate 0 ⟨1,1⟩ ⟨1,1⟩).isNone
#guard bogalusa.any fun p =>
  (advance p ⟨1,0⟩).homaZ > 0.10 && (advance p ⟨0,1⟩).crpZ < 0.01
#guard (scaled lpsFit none).isNone
#guard (scaled visceralFit (some (-90))) == some (-100)
#guard suites.any (fun ss => ss.length == 6)

end NutriForm.Validation.InflammatoryFeedback
