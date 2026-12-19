module
public import NutriForm.Insulin.Drinks

/-! A statistical transport test for Matsuda index change, separate from the
six-hour simulation. Higher Matsuda indicates greater estimated sensitivity.
Each arm has equal weight. No exposure slope is interpreted causally. -/
@[expose] public section
namespace NutriForm.Validation.Beverage
open Insulin.Drinks

structure Point where
  dose : Rat  -- percent of daily energy requirement supplied as beverage carbohydrate
  change : Rat
  deriving Repr, DecidableEq

/-- PMID 35458210, Table 2, rounded intervention minus baseline arm means.
Zero represents the aspartame comparison. Other Davis dose-study publications
share participants and do not supply test data here. -/
def train : List Point :=
  [⟨0,(39-36)/10⟩, ⟨10,(35-37)/10⟩, ⟨35/2,(32-35)/10⟩, ⟨25,(30-33)/10⟩]

structure Line where
  intercept : Rat
  slope : Rat
  deriving Repr, DecidableEq

def fitLine (rows : List Point) : Option Line := do
  let n : Rat := rows.length
  let sx := (rows.map Point.dose).sum
  let sy := (rows.map Point.change).sum
  let sxx := (rows.map fun r => r.dose*r.dose).sum
  let sxy := (rows.map fun r => r.dose*r.change).sum
  let det := n*sxx - sx*sx
  guard (0 < det)
  let slope := (n*sxy - sx*sy)/det
  return ⟨(sy - slope*sx)/n,slope⟩

inductive Hypothesis where
  | glucose | fructose | total | glucoseWithOligos
  deriving Repr, DecidableEq

def hypotheses : List Hypothesis := [.glucose, .fructose, .total, .glucoseWithOligos]

/-- Express exposure in equivalent HFCS-55 dose units. The last hypothesis
counts all the OJ oligosaccharide as eventual glucose equivalent. -/
def relative (h : Hypothesis) (d : Drink) : Rat :=
  match h with
  | .glucose => d.glucoseShare / Drink.hfcs55.glucoseShare
  | .fructose => d.fructoseShare / Drink.hfcs55.fructoseShare
  | .total => 1
  | .glucoseWithOligos => (d.glucoseShare+d.otherShare) / Drink.hfcs55.glucoseShare

def predict (l : Line) (h : Hypothesis) (d : Drink) (dose : Rat) :=
  l.intercept + l.slope * dose * relative h d

def sse (l : Line) : Rat :=
  (train.map fun r => (l.intercept + l.slope*r.dose - r.change)^2).sum

/-- Separate pilot PMID 33652807, sections 2.3 and 3. Both test arms were
assigned 25% of energy requirement from available beverage carbohydrate. -/
def orange (l : Line) (h : Hypothesis) := predict l h .orange 25
def sugar (l : Line) (h : Hypothesis) := predict l h .sucrose 25
def mae (l : Line) (h : Hypothesis) : Rat :=
  let a := orange l h - Pilot.orangeMatsuda
  let b := sugar l h - Pilot.sucroseMatsuda
  (max a (-a) + max b (-b)) / 2

end NutriForm.Validation.Beverage
