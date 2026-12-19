module
public import NutriForm.Validation.SugarTraining

/-! Numeric scoring only. The prediction module never calls these outcome functions.
Different endpoints stay in different rows of the report. -/
@[expose] public section
namespace NutriForm.Validation.Sugar

def outcome (id : String) : Option Rat :=
  match id with
  -- Hypercaloric phase, Johnston et al., 2013, Table 3.
  | "Johnston fructose" => some (170/100)
  | "Johnston glucose" => some (205/100)
  -- Table 2, PMID 35458210. Differences of rounded MRI-PDFF means.
  | "Davis HFCS 10%" => some ((13-12)/10)
  | "Davis HFCS 17.5%" => some ((16-14)/10)
  | "Davis HFCS 25%" => some ((28-23)/10)
  | _ => none

def absoluteError (prediction observed : Rat) := (prediction - observed).abs

structure Scores where
  fructoseAE : Rat
  glucoseAE : Rat
  hfcsMAE : Rat
  liverMAE : Rat
  ojAE : Rat
  sucroseAE : Rat
  matsudaMAE : Rat
  deriving Repr

def score (f : Forecast) : Option Scores := do
  let obs ← protocols.mapM (fun x => outcome x.id)
  guard (obs.length = f.liver.length)
  let errors := List.zipWith absoluteError f.liver obs
  let [fru,glu,h1,h2,h3] := errors | none
  let o := absoluteError f.oj Insulin.Drinks.Pilot.orangeMatsuda
  let s := absoluteError f.sucroseChange Insulin.Drinks.Pilot.sucroseMatsuda
  return ⟨fru, glu, (h1+h2+h3)/3, errors.sum/5, o, s, (o+s)/2⟩

/-- Pre-existing total-carbohydrate line and the separate glucose-only line.
The latter was the smallest two-arm MAE in the previous juice comparison. -/
def previousJuice (h : Beverage.Hypothesis) : Option Rat := do
  let l ← Beverage.fitLine Beverage.train
  return Beverage.mae l h

/-- Sensitivity to the unmeasured ad libitum compensation schedule.
Switch half of the modeled overfeeding days to equal-energy replacement.
This is a fixed alternate scenario, not a second fit. -/
def partialCompensation (m : Insulin.Integration.Model) (p : Protocol) : Option Rat :=
  let n := p.addDays / 2
  project m {p with addDays := n, replaceDays := p.replaceDays + p.addDays - n}

/-- Secondary stress tests. Same Johnston subjects, distinct earlier phase.
Lê groups have a nominally matched +35% protocol on the relative scale. -/
def maintenance (m : Insulin.Integration.Model) : Option (List Rat) :=
  (protocols.take 2).mapM fun x => project m {x with addDays := 0, replaceDays := 14}

def maintenanceObserved : List Rat := [29/100, -5/100]
def leObserved : List Rat := [76, 79]

end NutriForm.Validation.Sugar
