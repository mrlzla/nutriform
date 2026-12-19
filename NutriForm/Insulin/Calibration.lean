module
public import NutriForm.Insulin.Feeding

/-! Conditional calibration of an effective liver-lipid response, never of
human K50s. Input conventions and untested bridges are in docs/FEEDING.md. -/
@[expose] public section
namespace NutriForm.Insulin.Feeding

namespace Luukkonen
-- PMID 29844096. Study Design (fatty-acid proportions) and abstract Results
-- (relative IHTG changes). Idealize the added fat energy as the fatty-acid mix.
def days : Nat := 21
def energy : Rat := 1000
def satShare : Rat := 76/100
def unsatShare : Rat := 21/100

def oil (fractionSaturated : Rat) (kcal : Rat) : Packet :=
  ⟨0, fractionSaturated * kcal / 9, (1 - fractionSaturated) * kcal / 9, 0⟩

def sat := oil satShare energy
def unsat := oil unsatShare energy
def sugars := Arm.sugars.packet energy

structure Targets where
  satChange : Rat
  unsatChange : Rat
  sugarsChange : Rat
  deriving Repr, DecidableEq

def observed : Targets := ⟨55, 15, 33⟩

/-- Figure 2C and Results, Lipolysis. Relative changes of glycerol appearance
during hyperinsulinemia. The across-arm difference determines the effective tilt.
Applying this proportional contrast to daily release is an explicit assumption. -/
def satGlycerol : Rat := (231 - 208) / 208
def unsatGlycerol : Rat := (214 - 259) / 259
def tilt : Rat := (satGlycerol - unsatGlycerol) / (2 * (satShare - unsatShare))

def targetRate (percent : Rat) : Rat := percent * baseline.liver / (100 * days)

/-- Split the observed slope between direct partition and adipose delivery.
The fit assumes the full caloric supplement is retained and a constant reference
liver size. Return none if the requested split requires inadmissible fractions. -/
def fit (t : Targets) (viaRelease : Rat) : Option Routing :=
  let slope := (targetRate t.satChange - targetRate t.unsatChange) /
    (2 * (satShare - unsatShare))
  let center := targetRate t.satChange - slope * (2 * satShare - 1)
  let direct := (1 - viaRelease) * slope
  let released := viaRelease * slope / (100 * tilt)
  let spared := center / energy
  let mixRelease := lipolysis 200 (pancreas.insulin sugars)
  let mixDNL := energy / 10
  let dnl := (targetRate t.sugarsChange - spared * (energy - mixDNL) -
    released * (mixRelease - 100)) / mixDNL
  let r : Routing := ⟨(center + direct) / energy, (center - direct) / energy,
    spared, dnl, released, tilt⟩
  if 0 ≤ viaRelease ∧ viaRelease ≤ 1 ∧ r.valid then some r else none

def predict (r : Routing) (p : Packet) (surplus : Rat) (n : Nat) : Option Rat :=
  (feed pancreas r baseline p surplus n 40).map (fun x => liverChange x.pools)

def replay (r : Routing) : Option Targets := do
  let a ← predict r sat energy days
  let b ← predict r unsat energy days
  let c ← predict r sugars energy days
  return ⟨a,b,c⟩

def fitted (share : Rat) := fit observed share
def calibrated (share : Rat) := (fitted share).bind replay

/-- Only under equal retained energy and equal baselines, one common prediction
for the two fat arms is possible if their absolute error ranges intersect. -/
def commonCompatible (e : Rat) : Bool :=
  decide (0 ≤ e ∧ observed.satChange - e ≤ observed.unsatChange + e)
end Luukkonen

/-- All four arms have exactly the requested packet energy. The glucose arm
is an extrapolation. Pure fatty acids are distinct from the original food mixtures. -/
def arms : List Arm := [.glucose, .saturated, .unsaturated, .sugars]

def matched (r : Routing) (kcal surplus : Rat) (n : Nat) : Option (List (Arm × Result)) :=
  arms.mapM fun a => do
    let x ← feed pancreas r baseline (a.packet kcal) surplus n 40
    return (a, x)

/-- A composition-blind liver hypothesis. The other compartments still use
the same pancreatic and muscle equations. -/
def equalLiver : Routing := ⟨1/100, 1/100, 1/100, 1/100, 0, 0⟩


/- Johnston et al., PMID 23872500, hypercaloric glucose period. Only the
direction is compared. The denominator for the human change is different. -/
namespace Johnston
def days : Nat := 14
def reportedAbsoluteChange : Rat := 205 / 100

/-- User-specified scenario assumes the whole glucose packet is retained.
No energy requirement or realized energy balance is inferred from the study. -/
def projection (viaRelease kcal : Rat) : Option Rat := do
  let r ← Luukkonen.fitted viaRelease
  Luukkonen.predict r (Arm.glucose.packet kcal) kcal days

def positive (viaRelease kcal : Rat) : Option Bool :=
  (projection viaRelease kcal).map (fun v => decide (0 < v))

end Johnston


/-- Per-kcal hepatic retention term for fully retained pure glucose, before the
lipolysis change. The cutoff is defined only for a positive coefficient. -/
def glucoseRetention (r : Routing) := (19 * r.spared + r.dnl) / 20

def glucoseCutoff (r : Routing) : Option Rat :=
  if 0 < glucoseRetention r then some ((100 * r.released / glucoseRetention r - 500) / 2)
  else none

end NutriForm.Insulin.Feeding
