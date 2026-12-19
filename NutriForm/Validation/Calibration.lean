module
public import NutriForm.Validation.Interactions
public import NutriForm.Validation.HFCSInteraction

/-! Conditional uncertainty of fitted study means, distinct from between-study
heterogeneity and individual variation. All calculations up to display are rational. -/
@[expose] public section
namespace NutriForm.Validation.Calibration
open Interactions

structure Estimate where
  center : Rat
  variance : Rat
  deriving Repr, DecidableEq

/-- Ceiling of the standard error on a 0.000001 grid. -/
def Estimate.se (a : Estimate) : Rat :=
  let v := a.variance
  let k := Nat.sqrt (v.num.natAbs * 1000000000000 / v.den)
  let r : Rat := (k : Rat) / 1000000
  if r*r < v then r + 1/1000000 else r

structure LinearFit where
  coeff : List Rat
  /-- Effect of each training observation on every fitted coefficient. -/
  influence : List (List Rat)
  deriving Repr

def linearFit (xs : List (List Rat)) (ys ws : List Rat) : Option LinearFit := do
  let coeff ← weightedLS xs ys ws
  let effects ← (List.range ys.length).mapM fun i =>
    weightedLS xs ((List.range ys.length).map fun j => if i == j then 1 else 0) ws
  return ⟨coeff,effects⟩

def LinearFit.estimate (f : LinearFit) (x variances : List Rat) : Option Estimate := do
  guard (x.length == f.coeff.length && variances.length == f.influence.length &&
    variances.all (0 ≤ ·))
  let leverage := f.influence.map fun row => (dot x row)^2
  return ⟨dot x f.coeff, dot leverage variances⟩

structure PairedArm where
  arm : Arm
  beforeSE : Rat
  afterSE : Rat
  deriving Repr

def PairedArm.variance (a : PairedArm) (rho : Rat) : Rat :=
  a.beforeSE^2 + a.afterSE^2 - 2*rho*a.beforeSE*a.afterSE

/-- Baseline and follow-up SEMs from the same Table 2s as Interactions.train.
Order: aspartame, HFCS × 3, sucrose, fructose, glucose. -/
def davis : List PairedArm :=
  List.zipWith (fun a s => ⟨a,s/10,3/10⟩) train [3,2,2,2,3,3,2]

inductive Shape where
  | additive | product | separate (k : Rat) | shared (k : Rat)
  deriving Repr, DecidableEq

def Shape.design (s : Shape) (p : Exposure) : List Rat :=
  match s with
  | .additive => features .additive p
  | .product => features .product p
  | .separate k => [1,p.x/(k+p.x),p.y/(k+p.y)]
  | .shared k => [1,p.x/(k+p.x+p.y),p.y/(k+p.x+p.y)]

def Shape.valid : Shape → Bool
  | .separate k | .shared k => 0 < k
  | _ => true

structure Spec where
  shape : Shape
  weighted : Bool
  rho : Rat
  deriving Repr

def Spec.weights (s : Spec) (rows : List PairedArm) : Option (List Rat) := do
  guard (s.shape.valid && -1 ≤ s.rho && s.rho ≤ 1)
  let vs := rows.map (·.variance s.rho)
  guard (vs.all (0 < ·))
  return if s.weighted then vs.map (1 / ·) else List.replicate rows.length 1

/-- Leave one training arm out at a time. This tunes the curvature within
Davis only. All external arms remain outside this function. -/
def cv (s : Spec) : Option Rat := do
  let errors ← davis.zipIdx.mapM fun (a,i) => do
    let rows := davis.eraseIdx i
    let b ← weightedLS (rows.map (s.shape.design ·.arm.dose)) (rows.map (·.arm.change))
      (← s.weights rows)
    return (dot b (s.shape.design a.arm.dose) - a.arm.change)^2
  return errors.sum / davis.length

def grid : List Rat := [1/10,1/5,2/5,4/5,8/5,16/5,32/5]

def tune (family : Rat → Shape) (rho : Rat) (weighted := true) : Option Spec := do
  let first :: rest ← grid.mapM (fun k => do
    let s : Spec := ⟨family k,weighted,rho⟩
    return (s,← cv s)) | none
  return (rest.foldl (fun a b => if b.2 < a.2 then b else a) first).1

def fitDavis (s : Spec) : Option LinearFit := do
  linearFit (davis.map (s.shape.design ·.arm.dose)) (davis.map (·.arm.change))
    (← s.weights davis)

def primary (rho : Rat := 1/2) : Option (List Spec) := do
  return [⟨.additive,false,rho⟩,⟨.product,false,rho⟩,⟨.additive,true,rho⟩,
    ⟨.product,true,rho⟩,← tune .separate rho false,← tune .separate rho,
    ← tune .shared rho false,← tune .shared rho]

namespace Acute
open HFCSInteraction

def doses : List Exposure := [⟨0,0⟩,⟨pureDose,0⟩,⟨0,pureDose⟩,⟨mixedDose,mixedDose⟩]
def responses : List Rat := [yau.water,yau.glucose,yau.fructose,yau.freeMixture]
/-- Yau §3.2, SDs of signed first-hour serum glucose iAUC, n=7 crossover. -/
def sd : List Rat := [1217/100,5564/100,978/100,3833/100]
def n : Rat := 7

/-- A common saturation constant is determined by the half-dose mixture
relative to the full-dose pure responses, after subtracting water. -/
def halfDose (y : TrainingMeans) : Option Rat := do
  let total := y.glucose + y.fructose - 2*y.water
  let excess := y.freeMixture - y.water
  guard (0 < total ∧ total/2 < excess ∧ excess < total)
  return pureDose * (total-excess)/(2*excess-total)

def fitYau (s : Shape) (weighted : Bool) : Option LinearFit := do
  guard s.valid
  linearFit (doses.map s.design) responses
    (if weighted then sd.map (fun x => n/x^2) else List.replicate doses.length 1)

/-- Conditional variance for a fixed fitted rule, with an assumed common
correlation between a participant's four trial means. -/
def variance (scaled : List Rat) (rho : Rat) : Rat :=
  ((1-rho)*(scaled.map (· ^ 2)).sum + rho*scaled.sum^2) / n

def estimate (s : Shape) (weighted : Bool) (x : Exposure) (rho : Rat) :
    Option Estimate := do
  guard (0 ≤ rho ∧ rho ≤ 1)
  let b ← fitYau s weighted
  let z := s.design x
  let scaled := List.zipWith (fun a r => a * dot z r) sd b.influence
  return ⟨dot z b.coeff,variance scaled rho⟩

end Acute
end NutriForm.Validation.Calibration
