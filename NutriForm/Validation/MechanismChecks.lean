module
public import NutriForm.Validation.OmegaResponse
public import NutriForm.Validation.InterventionTransport
public import NutriForm.Validation.OilProcessing
public import NutriForm.Validation.SaltResponse
public import NutriForm.Validation.LipidCapacity
public import NutriForm.Validation.DiabetesLong

/-! Prediction comparisons are evaluated within family and within study.
    Reversals affect the held-out outcome while the fitted predictions stay fixed. -/
@[expose] public section
namespace NutriForm.Validation.MechanismChecks

def blocks : List (String × Option (List MechanismResult)) :=
  [("omega",OmegaResponse.results),("statin",ParticleTransport.results),
   ("intervention",InterventionTransport.results),("salt",SaltResponse.results),
   ("oil",OilProcessing.results),("capacity",LipidCapacity.results)]

def allRows : Except String (List MechanismResult) := do
  let groups ← blocks.mapM fun (key,candidate) => do
    let some rows := candidate | throw s!"Cannot fit or evaluate {key} contrasts."
    unless !rows.isEmpty && rows.all MechanismResult.valid do
      throw s!"Invalid result or study overlap in {key}."
    return rows
  return groups.flatten

def predictions (rows : List MechanismResult) : List (List String) :=
  rows.map fun r => [r.family,r.study,String.intercalate "|" r.training,r.unit,
    toString r.observed,toString r.baseline,toString r.extended,r.scale.label]

def mean (xs : List Float) := xs.sum / xs.length.toFloat

def error (rows : List MechanismResult) (reverse : Bool) (forecast : MechanismResult → Float) : Float :=
  mean (rows.map fun r =>
    ((if reverse then r.scale.reverse r.observed else r.observed) - forecast r).abs)

def mae (rows : List MechanismResult) (reverse extended : Bool) : Float :=
  error rows reverse (if extended then (·.extended) else (·.baseline))

/-- Probability that at least k studies prefer the extended model. Each
    study has a vote with the original outcome and one with reversed outcome. -/
def winProb (p : Rat) (k : Nat) (pairs : List (Bool × Bool)) : Rat :=
  if k == 0 then 1 else
  match pairs with
  | [] => 0
  | (a,b) :: tail =>
    let q := (if a then 1-p else 0) + (if b then p else 0)
    q * winProb p (k-1) tail + (1-q) * winProb p k tail

def summary (rows : List MechanismResult) : Except String (List (List String)) := do
  let mut out := #[]
  for family in (rows.map (·.family)).eraseDups do
    let sub := rows.filter (·.family == family)
    let some r := sub.head? | throw "Empty mechanism group."
    let ids := (sub.map (·.study)).eraseDups
    unless ids.length ≤ 12 && sub.all (·.unit == r.unit) do throw s!"Check count or units in {family}."
    let studies := ids.map fun name => sub.filter (·.study == name)
    let loss := fun rev ext => mean (studies.map fun g => mae g rev ext)
    let wins := fun g rev => decide (mae g rev true + 1e-10 < mae g rev false)
    let pairs := studies.map fun g => (wins g false,wins g true)
    -- A model that also wins on the swapped outcome has not predicted its direction.
    let directional := pairs.map fun (a,b) => (a && !b,false)
    let n := ids.length
    let vote := directional.countP Prod.fst
    -- The worst omission removes one win. A single excluded study is insufficient.
    let stable := n > 1 && vote > 0 && 2*(vote-1) > n-1
    let noChange := mean (studies.map fun g => error g false (fun _ => 0))
    for pct in ([0,5,10,15,20] : List Nat) do
      let p : Rat := pct/100
      let mass := winProb p (n/2+1) directional
      let u := pct.toFloat/100
      let expected := fun ext => (1-u)*loss false ext + u*loss true ext
      let pass := stable && decide (mass ≥ 9/10) && decide (loss false true + 1e-10 < loss false false)
        && decide (expected true + 1e-10 < expected false) && decide (loss false true + 1e-10 < noChange)
      out := out.push [family,r.unit,toString pct,toString n,toString sub.length,
        toString noChange,
        toString (loss false false),toString (loss false true),
        toString (pairs.countP Prod.fst),toString vote,
        toString (expected false),toString (expected true),
        DiabetesLong.decimal 9 (winProb p (n/2+1) pairs),DiabetesLong.decimal 9 mass,toString pass]
  return out.toList

def report (mode : String) : Except String (String × List (List String)) := do
  let rows ← allRows
  match mode with
  | "mechanisms" => return ("family,study,training,unit,observed,baseline,extended,scale",predictions rows)
  | "mechanism-stress" =>
    return ("family,unit,pct,studies,contrasts,no_change_mae,baseline_mae,extended_mae,study_wins,direction_wins,expected_baseline_mae,expected_extended_mae,p_majority_win,p_direction_majority,passes",← summary rows)
  | _ => throw "Choose mechanisms or mechanism-stress."

end NutriForm.Validation.MechanismChecks
