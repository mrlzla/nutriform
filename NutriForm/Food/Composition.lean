module
public import Std
public import NutriForm.Insulin.Products

/-! Edible-portion accounting. Amounts retain their analytical definitions.
Missing, trace and below-limit results must never silently become zero. -/
@[expose] public section
namespace NutriForm.Food

inductive Measure where
  | g | mg | mcg | kcal | kj | iu
  deriving Repr, DecidableEq, BEq

def Measure.symbol : Measure → String
  | .g => "g" | .mg => "mg" | .mcg => "µg" | .kcal => "kcal" | .kj => "kJ" | .iu => "IU"

inductive Quantity where
  | value (x : Rat)
  | estimate (x : Rat)
  | below (limit : Rat)
  | trace
  | undetected
  | missing
  deriving Repr, DecidableEq, BEq

def Quantity.numeric : Quantity → Option Rat
  | .value x | .estimate x => some x
  | _ => none

def Quantity.scale (k : Rat) : Quantity → Quantity
  | .value x => .value (k*x)
  | .estimate x => .estimate (k*x)
  | .below x => if k = 0 then .value 0 else .below (k*x)
  | .trace => .trace
  | .undetected => .undetected
  | .missing => .missing

/-- Only quantified contributions give a numerical total. -/
def Quantity.plus (a b : Quantity) : Quantity :=
  match a, b with
  | .value x, .value y => .value (x+y)
  | _, _ => match a.numeric, b.numeric with
    | some x, some y => .estimate (x+y)
    | _, _ => .missing

structure Fact where
  key : String
  group : String
  unit : Measure
  title : String
  amount : Quantity
  method : String := ""
  deriving Repr, DecidableEq

structure Profile where
  id : String
  title : String
  basis : Rat
  volume : Bool := false
  category : String := ""
  source : String := ""
  facts : List Fact
  history : List String := []
  deriving Repr

def Profile.find? (p : Profile) (k : String) : Option Fact :=
  p.facts.find? fun f => f.key == k

def Profile.read (p : Profile) (k : String) (u : Measure) : Quantity :=
  match p.find? k with
  | some f => if f.unit == u then f.amount else .missing
  | none => .missing

def Profile.portion (p : Profile) (size : Rat) : Option Profile := do
  guard (0 < size ∧ 0 < p.basis)
  return {p with basis := size, facts := p.facts.map fun f =>
    {f with amount := f.amount.scale (size/p.basis)}}

/-- The user supplies the final mass. True retention is applied to amounts,
not concentrations. No factor means the cooked quantity is unknown. -/
structure Process where
  code : String
  group : String
  title : String
  factors : List (String × Rat)
  deriving Repr

def retain (q : Quantity) (factor : Option Rat) : Quantity :=
  match factor with
  | some f => if 0 ≤ f ∧ f ≤ 1 then q.scale f else .missing
  | none => .missing

def Profile.process (p : Profile) (r : Process) (yieldGrams : Rat) : Option Profile := do
  guard (!p.volume && p.category == r.group && p.id.startsWith "us")
  guard (0 < yieldGrams ∧ 0 < p.basis)
  return {p with
    basis := yieldGrams
    history := p.history ++ [r.code ++ " " ++ r.title],
    facts := p.facts.map fun f =>
      {f with amount := retain f.amount (r.factors.lookup f.key)}}

/-- Ideal water-only dilution or evaporation. It cannot remove more water
than the batch contains. No thermal degradation is implied. -/
def Profile.water (p : Profile) (grams : Rat) : Option Profile := do
  guard (!p.volume && decide (0 < p.basis + grams))
  let some w := (p.read "water" .g).numeric | none
  guard (0 ≤ w + grams)
  return {p with
    basis := p.basis + grams
    history := p.history ++ [s!"water {grams} g"],
    facts := p.facts.map fun f =>
      if f.key == "water" then {f with amount := .estimate (w+grams)} else f}

/-- Experimental removal of insoluble material. All other measured components
are held fixed by assumption; no stand-in for a measured juicing yield. -/
def Profile.removeFiber (p : Profile) (grams : Rat) : Option Profile := do
  guard (!p.volume && decide (0 ≤ grams ∧ grams < p.basis))
  let some v := (p.read "fiber" .g).numeric | none
  guard (grams ≤ v)
  return {p with
    basis := p.basis - grams
    history := p.history ++ [s!"selective fiber removal {grams} g"],
    facts := p.facts.map fun f =>
      if f.key == "fiber" then {f with amount := .estimate (v-grams)}
      else if f.group == "fiber" || f.key == "total-carb" || f.unit == .kcal || f.unit == .kj then
        {f with amount := .missing}
      else f}

/-- Scalar sensitivity terms are per one native unit, always explicit.
This model makes no clinical assertion about the sign or size of any term. -/
structure Term where
  key : String
  unit : Measure
  coefficient : Rat
  partner : Option (String × Measure) := none
  deriving Repr

def contribution (p : Profile) (t : Term) : Option Rat := do
  let amount ← (p.read t.key t.unit).numeric
  match t.partner with
  | none => return t.coefficient * amount
  | some (other,u) =>
    let y ← (p.read other u).numeric
    return t.coefficient * amount * y

def Term.label (t : Term) : String :=
  match t.partner with
  | none => t.key
  | some (name,_) => t.key ++ "*" ++ name

def uptake (p : Profile) (base : Rat) (terms : List Term) : Option Rat := do
  let effects ← terms.mapM (contribution p)
  return Insulin.Matrix.clipUnit (base - effects.sum)

/-- A retained amount and an unabsorbed amount, both in the input unit. -/
def available (dose fraction : Rat) : Option (Rat × Rat) := do
  guard (0 ≤ dose ∧ 0 ≤ fraction ∧ fraction ≤ 1)
  return (dose*fraction, dose-dose*fraction)

/-- An illustrative apparent-disappearance ledger with user-specified fractions.
An explicit partition prevents summing a fiber total with its constituents. -/
structure Substrate where
  grams : Rat
  disappearance : Rat
  deriving Repr

def digestFiber (xs : List Substrate) : Option (Rat × Rat) := do
  let parts ← xs.mapM fun x => available x.grams x.disappearance
  return ((parts.map Prod.fst).sum, (parts.map Prod.snd).sum)

end NutriForm.Food
