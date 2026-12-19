module
public import NutriForm.Insulin.Dynamics
public import NutriForm.Insulin.Calibration

/-! A refinement of the six-hour energy ledger. Visceral fat is included
inside adipose, never added to it. Store changes are in kcal. -/
@[expose] public section
namespace NutriForm.Insulin.Adipose

inductive Oil where
  | palm | sunflower
  deriving Repr, DecidableEq

/-- Rosqvist et al. 2014, Table 2, MRI changes, 49 days. -/
structure Gain where
  totalL : Rat
  visceralL : Rat
  liverPP : Rat
  deriving Repr

def anchor : Oil → Gain
  | .palm => ⟨15/10,22/100,56/100⟩
  | .sunflower => ⟨97/100,11/100,4/100⟩

def visceralShare (oil : Oil) := (anchor oil).visceralL / (anchor oil).totalL

/-- Hyperinsulinemic glycerol appearance ratios after 21 days in Luukkonen.
Not a measure of fat released at a person's actual fasting insulin. -/
def clampReleaseRatio (satShare : Rat) : Option Rat := do
  let a := Feeding.Luukkonen.unsatShare
  let b := Feeding.Luukkonen.satShare
  guard (a ≤ satShare ∧ satShare ≤ b)
  let t := (satShare-a)/(b-a)
  return 1 + (1-t)*Feeding.Luukkonen.unsatGlycerol + t*Feeding.Luukkonen.satGlycerol

structure State where
  body : Dynamics.State := Dynamics.reference
  visceral : Rat := 8000
  deriving Repr

def State.other (s : State) := s.body.lipid.adipose - s.visceral

structure Settings where
  /-- Fraction of net adipose expansion assigned to visceral tissue. -/
  share : Rat
  /-- Optional scenario ceiling for non-visceral adipose kcal. -/
  capacity : Option Rat := none
  /-- Liver's share of any redirected energy. The rest goes to muscle. -/
  liverShare : Rat := 1/2
  deriving Repr

structure Frame where
  state : State
  mobilized : Rat
  restored : Rat
  redirected : Rat
  deriving Repr

def redirect (s : Dynamics.State) (energy toLiver : Rat) : Dynamics.State :=
  {s with lipid :=
    ⟨s.lipid.adipose-energy,s.lipid.liver+energy*toLiver,s.lipid.muscle+energy*(1-toLiver)⟩}

/-- The upstream step already accounts for insulin-regulated lipolysis,
re-esterification and oxidation. Partition only its net change. On net loss
both depots shrink proportionally. Limit capacity only for new deposition. -/
def step (p : Dynamics.Settings) (k : Settings) (s : State) (u : Dynamics.Input) :
    Option Frame := do
  guard (0 ≤ k.share ∧ k.share ≤ 1 ∧ 0 ≤ k.liverShare ∧ k.liverShare ≤ 1 ∧
    0 ≤ s.visceral ∧ 0 ≤ s.other ∧ k.capacity.all (s.other ≤ ·))
  let f ← Dynamics.step p s.body u
  let delta := f.state.lipid.adipose - s.body.lipid.adipose
  let vat := if delta < 0 then s.visceral * f.state.lipid.adipose / s.body.lipid.adipose
             else s.visceral + delta*k.share
  let redirected := k.capacity.elim 0 fun cap => max 0 (f.state.lipid.adipose - vat - cap)
  let out : State := ⟨redirect f.state redirected k.liverShare,vat⟩
  guard (out.body.valid p ∧ 0 ≤ out.visceral ∧ 0 ≤ out.other ∧ k.capacity.all (out.other ≤ ·))
  return ⟨out,f.fat.mobilized,f.fat.restored,redirected⟩

end NutriForm.Insulin.Adipose
