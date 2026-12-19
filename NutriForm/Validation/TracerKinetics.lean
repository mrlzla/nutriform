module
public import NutriForm.Validation.ArteryTransfer

/-! Human carotid tracer transfer, rupture repair and clot clearance. These
    rates belong to different compartments, clocks and treatment conditions. -/
@[expose] public section
namespace NutriForm.Validation.TracerKinetics
open Artery (mean removalRate)
open NutriForm.Insulin.Artery (run validNumbers)

structure Tracer where
  tissue : String
  entry : Float
  disappearance : Float
  specimens : Array (Float × Float)

/-- Shaikh et al., Tables 2–3. Paired corrected clearance and apparent
    short-duration clearance as a percentage of the corrected value. -/
def elevated : Tracer := ⟨"elevated",1.18,0.11,
  #[(1.90,86),(0.67,88),(1.27,89),(3.99,65),(0.36,72),(0.52,88),
    (1.53,76),(0.59,71),(0.76,96),(0.21,88)]⟩

def flat : Tracer := ⟨"nonelevated",0.55,0.13,
  #[(0.29,89),(0.16,81),(0.49,73),(0.45,66),(0.11,96),(1.79,71)]⟩

def shortWindow (t : Tracer) := mean (t.specimens.map fun (k,percent) => k*percent/100)

/-- With nonnegative tracer exposure the apparent recovery is a weighted
    average over tracer ages. The center scenario assumes flat input. -/
def recovery (k rate time : Float) : Option (Float × Float × Float) := do
  guard (validNumbers [k,rate,time] && time > 0)
  let a := rate*time
  let f := if a < 0.000001 then 1-a/2+a*a/6 else (1-Float.exp (-a))/a
  return (k * Float.exp (-a),k*f,k)

def tracerReport (t : Tracer) : Option String := do
  let (lo,y,hi) ← recovery t.entry t.disappearance 3
  let observed := 0.405
  let b := shortWindow t
  return s!"Shaikh {t.tissue} -> Nielsen (3 h) observed={observed} halfHours={Float.log 2/t.disappearance} empirical={b} kinetic={y} range={lo}..{hi} empiricalAE={(b-observed).abs} kineticAE={(y-observed).abs}"

/-- Exact exponential loss in the absence of a source. This is a lower
    bound on the loss rate for a nonnegative, unknown constant source. -/
def lossRate (a b duration : Float) : Option Float := do
  guard (validNumbers [a,b,duration] && duration > 0 && b > 0 && a ≥ b)
  let k := (Float.log a - Float.log b) / duration
  guard k.isFinite
  return k

/-- A different rate and a compensating source recreate the same endpoints. -/
def compatibleSource (a b duration k : Float) : Option Float := do
  guard (k.isFinite && k > (← lossRate a b duration))
  let r := Float.exp (-k*duration)
  guard (r < 1)
  let u := k*(b-a*r)/(1-r)
  guard (u ≥ 0 && u.isFinite)
  return u

structure Thrombus where
  name : String
  days : Float
  before : Float
  after : Float
  useMean : Bool

def clotChecks : List Thrombus := [
  ⟨"Amabile-mean",3.9,9.6,3.6,true⟩,
  ⟨"ARISE-add-on-median",6,12.94,2.21,false⟩,
  ⟨"ARISE-control-median",7,11.45,8.23,false⟩,
  ⟨"EROSION-later-mean",365,9.2,1.3,true⟩,
  ⟨"EROSION-later-median",365,3.7,0.1,false⟩]

/-- Matched EROSION n=49 summaries, Table 2 of the one-year report. -/
def matched (useMean : Bool) : Float × Float :=
  if useMean then (9.2,1.5) else (3.7,0.3)

def clotReport (t : Thrombus) : Option String := do
  let (a,b) := matched t.useMean
  let k ← lossRate a b (365/12)
  let pred := t.before*Float.exp (-k*t.days)
  -- Original implicit 24-steps/year scenario with median 3.7 -> 0.2.
  let old ← run {coagulation := 0, lysis := removalRate (0.2/3.7) (1/12)}
    {clot := t.before} [(t.days/365,{supply := 1})]
  let exactOld := t.before*Float.exp (-(← lossRate 3.7 0.2 (365/12))*t.days)
  let hold := t.before*b/a
  return s!"{t.name} days={t.days} kPerDay={k} observed={t.after} original={old.clot} originalExact={exactOld} matched={pred} originalAE={(old.clot-t.after).abs} matchedAE={(pred-t.after).abs} fixedFractionAE={(hold-t.after).abs} noChangeAE={(t.before-t.after).abs}"

def repairReport : Option String := do
  let k ← lossRate 28 14 (22/12)
  let pred := 1 - Float.exp (-k)
  -- The independent year-one IVUS and OCT series are not pooled.
  return s!"Rioufol -> Hong and Kakizaki kPerYear={k} predicted={pred} fixed=0.5 Hong={4/14.0} Kakizaki={21/41.0} HongAE={(4/14.0-pred).abs} KakizakiAE={(21/41.0-pred).abs}"

def report : Option (List String) := do
  return [← tracerReport elevated,← tracerReport flat,← repairReport] ++
    (← clotChecks.mapM clotReport)

end NutriForm.Validation.TracerKinetics
