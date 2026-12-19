module
public import NutriForm.Insulin.Dynamics

/-! Test whether the results require distinguishing beverage ingredients.
The alternative first-pass pathway is a sensitivity experiment, not a fit. -/
@[expose] public section
namespace NutriForm.Insulin.Drinks
open Dynamics

inductive Drink where
  | glucose | fructose | hfcs55 | sucrose | orange
  deriving Repr, DecidableEq

def all : List Drink := [.glucose, .fructose, .hfcs55, .sucrose, .orange]

/-- Fractions of carbohydrate, with sucrose split 50:50 by energy.
Orange juice uses the product composition in PMID 33652807, section 2. -/
def Drink.fractions : Drink → Rat × Rat × Rat
  | .glucose => (1,0,0)
  | .fructose => (0,1,0)
  | .hfcs55 => (45/100,55/100,0)
  | .sucrose => (1/2,1/2,0)
  | .orange => (43/100,45/100,12/100)

def Drink.glucoseShare (d : Drink) := d.fractions.1
def Drink.fructoseShare (d : Drink) := d.fractions.2.1
def Drink.otherShare (d : Drink) := d.fractions.2.2

inductive Mode where
  | replace | add
  deriving Repr, DecidableEq

/-- Replace equal background carbohydrate, or add the drink on top.
For one quarter of daily grams, 4 kcal/g cancels the 1/4 factor. -/
def dailyStep (m : Mode) (grams : Rat) : Input :=
  {maintenance with carb := if m = .add then maintenance.carb + grams else maintenance.carb}

def divert (s : State) (d : Drink) (grams route : Rat) : State :=
  {s with lipid := {s.lipid with liver := s.lipid.liver + grams * d.fructoseShare * route}}

def remaining (u : Input) (d : Drink) (grams route : Rat) : Input :=
  {u with carb := u.carb - grams * d.fructoseShare * route}

/-- The diverted share enters liver lipid after the ordinary step. All other
carbohydrate, including oligosaccharides, is treated as glucose equivalent. -/
def step (p : Settings) (s : State) (m : Mode) (d : Drink) (grams route : Rat) :
    Option State := do
  guard (0 ≤ grams ∧ 0 ≤ route ∧ route ≤ 1 ∧ (m = .add ∨ grams ≤ maintenance.carb))
  let x ← Dynamics.step p s (remaining (dailyStep m grams) d grams route)
  return divert x.state d grams route

def simulate (p : Settings) (m : Mode) (d : Drink) (grams route : Rat) (n : Nat) :
    Option State := do
  guard (0 < n)
  (List.range (4*n)).foldlM (fun s _ => step p s m d grams route) reference

/- Source-specific observations. A point contrast between groups is separate
from the reported between-group p value, and from a comparison with HFCS. -/
namespace Pilot
def orangeMatsuda : Rat := -40/100
def sucroseMatsuda : Rat := -1
def betweenP : Rat := 53/100
def contrast := orangeMatsuda - sucroseMatsuda
end Pilot

end NutriForm.Insulin.Drinks

namespace NutriForm.Insulin.Drinks.Tracer
/- Geidl-Flueck et al., PMID 33684506. Basal hepatic fractional secretion
rate medians (%/day). Control and pure fructose both have zero glucose from
the test beverage. Treat arms as exact only for an arithmetic compatibility test. -/
def control : Rat := 91/10
def glucose : Rat := 11
def fructose : Rat := 197/10
def sucrose : Rat := 208/10
def dose : Rat := 80

def glucoseOnly (g : Rat) : Rat := control + (glucose - control) * g / dose
def additive (g f : Rat) : Rat := glucoseOnly g + (fructose - control) * f / dose
def tolerance : Rat := (fructose - control) / 2

end NutriForm.Insulin.Drinks.Tracer
