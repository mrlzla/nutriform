module
public import NutriForm.Validation.Benchmark
public import NutriForm.Food.Processing
meta import NutriForm.Validation.Benchmark

/-! Food chemistry and human interventions use separate measurement scales.
    Cooking conditions are inputs to an experiment, not food safety advice. -/
@[expose] public section
namespace NutriForm.Validation.DietaryGlycation
open Benchmark

inductive Species where
  | cml | cel | mgH1
  deriving BEq, Repr, DecidableEq

structure Portion where
  species : Species
  grams : Rat
  mgPerKg : Option Rat
  deriving Repr

def ingestedMg (s : Species) (foods : List Portion) : Option Rat := do
  let selected := foods.filter (·.species == s)
  guard (!selected.isEmpty)
  let doses ← selected.mapM fun x => do
    guard (x.grams ≥ 0)
    if x.grams == 0 then return 0
    let level ← x.mgPerKg
    guard (level ≥ 0 && level ≤ 1000000)
    return level*x.grams/1000
  return doses.sum

/-- Sealed ground beef, Sun et al. 2015. Use the 65 C rate and published
    activation energy, with no extrapolation to roasting or frying. -/
def formed (s : Species) (tempC minutes : Float) : Option Float := do
  guard (tempC.isFinite && minutes.isFinite && tempC ≥ 65 && tempC ≤ 100 &&
    minutes ≥ 0 && minutes ≤ 60)
  let (k,e) ← match s with
    | .cml => some (0.031,61010.0)
    | .cel => some (0.044,29210.0)
    | .mgH1 => none
  let logRatio := e/8.314462618 * (1/338.15 - 1/(tempC+273.15))
  return minutes*k*logRatio.exp

/-- A measured surface/interior model for a single analyte. Both assays
    are mg per kg dry solids. Moisture and browned mass share are fractions of
    wet mass. No inference from colour alone. -/
structure Region where
  water : Rat
  dryMgPerKg : Option Rat

def wet (r : Region) : Option Rat := do
  let c ← r.dryMgPerKg
  guard (r.water ≥ 0 && r.water ≤ 1 && c ≥ 0 && c ≤ 1000000)
  return (1-r.water)*c

def portion (s : Species) (grams browned : Rat) (surface center : Region) :
    Option Portion := do
  guard (browned ≥ 0 && browned ≤ 1 && grams ≥ 0)
  if grams == 0 then return ⟨s,0,none⟩
  let x ← if browned == 0 then some 0 else wet surface
  let y ← if browned == 1 then some 0 else wet center
  return ⟨s,grams,some (browned*x+(1-browned)*y)⟩

/-- Uribarri 2010 chicken breast observations. ELISA kU per 100 g can
    never enter a mass-dose calculation through this API. -/
inductive Preparation where
  | boiled | grilled | panFried | breadedDeepFried
  deriving Repr

structure Immunoassay where
  kiloUnits : Rat
  deriving DecidableEq, Repr

def chicken (g : Rat) (method : Preparation) : Option Immunoassay := do
  guard (g ≥ 0)
  let value : Rat := match method with
    | .boiled => 1210
    | .grilled => 4849
    | .panFried => 4938
    | .breadedDeepFried => 9722
  return ⟨g*value/100⟩

structure Trial where
  id : String
  days : Nat
  daily : Species → Rat × Rat
  clamp : Rat
  deriving Inhabited

/-- High minus low intake. Outcome is the clamp M contrast, high minus low.
    The first study reported cumulative 14-day food intakes. -/
def melbourne : Trial :=
  ⟨"de Courten 2016",14,(fun
    | .cml => (43/14,59/14)
    | .cel => (28/14,44/14)
    | .mgH1 => (253/14,344/14)), -2.1⟩

def maastricht : Trial :=
  ⟨"deAGEing 2022",28,(fun
    | .cml => (2.63,7.02)
    | .cel => (1.69,9.03)
    | .mgH1 => (13.44,49.67)), 0.25⟩

def contrast (trial : Trial) (s : Species) : Rat :=
  let (lo,hi) := trial.daily s
  hi-lo

/-- One contrast cannot estimate a joint response to three co-varying
    compounds. Each candidate uses one tracer of the menu change. -/
def forecast (anchor target : Trial) (s : Species) : Option Rat := do
  let ref := contrast anchor s
  guard (ref > 0 && contrast target s ≥ 0)
  return anchor.clamp * contrast target s / ref

def check (a b : Trial) (s : Species) (tag : String) : Option Suite := do
  let make := fun (t : Trial) => do
    let y ← forecast a t s
    pure (Row.mk t.id "High minus low" t.clamp 0 y (min y a.clamp) (max y a.clamp))
  let m := Suite.mk ("AGE clamp " ++ tag) "High minus low dietary AGE clamp sensitivity"
    "mg/kg/min" "No change" "Daily dose contrast" [← make a] [← make b]
    "Daily dose versus fixed training effect bounds. Same menu comparison across compounds. Different durations and designs."
  guard m.valid
  return m

def suites : Option (List Suite) := do
  return [← check melbourne maastricht .cml "CML",
    ← check melbourne maastricht .cel "CEL",
    ← check melbourne maastricht .mgH1 "MG-H1",
    ← check maastricht melbourne .cml "CML reverse"]

#guard chicken 90 .boiled == some ⟨1089⟩
#guard ingestedMg .cml [⟨.cml,100,some 5⟩,⟨.cel,100,some 7⟩] == some (1/2)
#guard (ingestedMg .mgH1 [⟨.mgH1,80,none⟩]).isNone
#guard ((portion .cml 100 0.2 ⟨0.2,some 10⟩ ⟨0.6,some 2⟩).bind
  (fun p => ingestedMg .cml [p])) == some 0.224
#guard (formed .cml 190 5).isNone
#guard (formed .mgH1 80 10).isNone
#guard (check melbourne melbourne .cel "same").isNone
#guard suites.any fun ss => ss.all fun s => (assess s).any (fun (_,r) => r.model > r.baseline)

end NutriForm.Validation.DietaryGlycation
