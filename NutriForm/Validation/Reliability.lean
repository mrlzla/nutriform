module
public import NutriForm.Validation.ClaimTransfer
public import NutriForm.Validation.ReliabilityFit
public import NutriForm.Validation.DiabetesLong
public import NutriForm.Numbers

/-! Stress tests of the existing claim transfer registry. Fixed holdouts are never
    used for fitting, scale choice or source perturbations. Votes are descriptive
    comparisons of signed estimates after the forecasts have been scored. -/
@[expose] public section
namespace NutriForm.Validation.Reliability

open Evidence ClaimTransfer
open CLI (ratToFloat)

def levels : List Nat := [0,5,10,15,20]

def reference : Scale → Option Float
  | .percentagePoints | .mgDL => some 10
  | .mmolL => some 0.259
  | .kg => some 2
  | s => if s.isRatio then some 0.25 else none

def studies (f : Family) : Option (List ClaimTransfer.Observation) := do
  let obs ← (f.training ++ f.excluded).mapM (observation f)
  let ids := obs.map (·.cohort)
  guard (ids.eraseDups.length == ids.length && obs.length ≤ 4)
  guard (!f.scale.isRatio || obs.all fun x => x.value > 0)
  return obs

def direction (x : Rat) : Int := if x > 0 then 1 else if x < 0 then -1 else 0

/-- Probability of the original strict majority under independent comparator
    reversal. Ties never count as preserved. Work in exact rational arithmetic. -/
def retain (p : Rat) (target : Int) (votes : List Int) (total : Int := 0) : Rat :=
  match votes with
  | [] => if target * total > 0 then 1 else 0
  | v::vs => (1-p)*retain p target vs (total+v) + p*retain p target vs (total-v)

def directions (f : Family) : Option (List (List String)) := do
  let rows ← evaluateFamily f
  let obs ← studies f
  let gap ← agreement f
  let null := f.scale.nullValue
  let votes := obs.map fun a => direction (a.value-null)
  let total := votes.sum
  let sign := if 2*(votes.filter (· > 0)).length > votes.length then (1 : Int)
    else if 2*(votes.filter (· < 0)).length > votes.length then -1 else 0
  -- No exact nulls in this release. Refuse an ambiguous denominator if it changes.
  guard (!votes.contains 0)
  let agree := sign != 0 && rows.all fun r =>
    direction (r.model.cautious-null) == sign && direction (r.test.value-null) == sign
  let stable := sign != 0 && votes.all fun v => sign*(total-v) > 0
  let label := if sign == 0 then "tie" else if sign == 1 then "higher" else "lower"
  return levels.map fun (pct : Nat) =>
    let prob := retain ((pct : Rat)/100) sign votes
    let pass := agree && stable && decide (prob ≥ 9/10)
    [f.id, f.scale.unit, toString pct, toString f.training.length, toString f.excluded.length,
      toString gap.intervals, toString gap.separated, label, toString agree, toString stable,
      if sign == 0 then "NA" else DiabetesLong.decimal 6 prob, toString pass]

structure Point where
  prediction : Float
  sd : Float
  wide : List Float

def estimate (ratio : Bool) (ys : List Float) (scale p : Float) : Option Point := do
  let m ← ReliabilityFit.fit ys scale p
  let prediction := if ratio then m.estimate.exp else m.estimate
  guard (prediction.isFinite && (!ratio || prediction > 0))
  return ⟨prediction,m.sd,m.wide⟩

/-- The excluded value never enters the fit. Use the actual source list that
    ClaimTransfer recorded, including for the secondary rotating folds. -/
def inputs (obs : List ClaimTransfer.Observation) (ratio : Bool) (row : Forecast) : Option (List Float) := do
  guard (!(row.model.train.contains row.test.cohort))
  row.model.train.mapM fun name => do
    let a ← obs.find? (·.cohort == name)
    let v := ratToFloat a.value
    let y := if ratio then v.log else v
    guard y.isFinite
    return y

def multipliers : List Float := [0.5,1,2]

def predictions (f : Family) : Option (List (List String)) := do
  let obs ← studies f
  let s ← reference f.scale
  let mut out := #[]
  for rotation in [false,true] do
    for row in ← evaluateFamily f rotation do
      let ys ← inputs obs f.scale.isRatio row
      for factor in multipliers do
        for pct in levels do
          let m ← estimate f.scale.isRatio ys (s*factor) (pct.toFloat/100)
          out := out.push [f.id, if rotation then "rotate" else "fixed",
            String.intercalate " / " row.model.train, row.test.cohort, f.scale.unit,
            toString pct, toString factor, toString (s*factor),
            toString (ratToFloat row.test.value),toString (ratToFloat row.model.nullValue),
            toString (ratToFloat row.model.average),toString (ratToFloat row.model.cautious),
            toString m.prediction, toString m.sd, String.intercalate " / " (m.wide.map toString)]
  return out.toList

inductive Scenario where
  | unchanged | reverse | gross

def scenarios : List (String × Scenario) :=
  [("original",.unchanged),("reverse",.reverse),("gross",.gross)]

/-- Enumerate altered source observations on the working scale. Hold the size
    of a gross error fixed across sensitivity analyses of the fitting scale. -/
def alter (scenario : Scenario) (s p : Float) : List Float → List (Float × List Float)
  | [] => [(1,[])]
  | y::ys =>
    let tail := alter scenario s p ys
    let choices : List (Float × Float) := match scenario with
      | .unchanged => [(1,y)]
      | .reverse => [(1-p,y),(p,-y)]
      | .gross => [(1-p,y),(p/2,y-5*s),(p/2,y+5*s)]
    choices.flatMap fun (w,z) => tail.map fun (v,xs) => (w*v,z::xs)

structure Loss where
  weight : Float := 0
  null : Float := 0
  average : Float := 0
  cautious : Float := 0
  regular : Float := 0
  robust : Float := 0

def risk (f : Family) (obs : List ClaimTransfer.Observation) (rows : List Forecast)
    (scenario : Scenario) (factor p : Float) : Option Loss := do
  let s ← reference f.scale
  let ratio := f.scale.isRatio
  let z := ratToFloat f.scale.nullValue
  let mut loss : Loss := {}
  for row in rows do
    let ys ← inputs obs ratio row
    let target := ratToFloat row.test.value
    for (mass,xs) in alter scenario s p ys do
      if mass == 0 then continue
      let w := mass / rows.length.toFloat
      let sum := (xs.map fun y => if ratio then y.exp else y).sum
      let base ← estimate ratio xs (s*factor) 0
      let mix ← estimate ratio xs (s*factor) p
      let err := fun (x : Float) => w*(target-x).abs
      loss := {
        weight := loss.weight+w, null := loss.null+err z,
        average := loss.average+err (sum/xs.length.toFloat),
        cautious := loss.cautious+err ((sum+z)/(xs.length.toFloat+1)),
        regular := loss.regular+err base.prediction, robust := loss.robust+err mix.prediction}
  guard ((loss.weight-1).abs < 1e-10)
  guard ([loss.null,loss.average,loss.cautious,loss.regular,loss.robust].all Float.isFinite)
  return loss

def risks (f : Family) : Option (List (List String)) := do
  let obs ← studies f
  let rows ← evaluateFamily f
  let mut out := #[]
  for (name,scenario) in scenarios do
    for factor in multipliers do
      for pct in levels do
        let l ← risk f obs rows scenario factor (pct.toFloat/100)
        out := out.push ([f.id,name,f.scale.unit,toString pct,toString factor] ++
          [l.null,l.average,l.cautious,l.regular,l.robust].map toString)
  return out.toList

def table (mode : String) : Option (String × (Family → Option (List (List String)))) :=
  match mode with
  | "directions" => some ("family,unit,pct,training,excluded,intervals,intervals_supporting_training_direction,majority,holdout_agreement,leave_one_stable,retained,passes",directions)
  | "rows" => some ("family,split,training,excluded,unit,pct,multiplier,scale,observed,null,average,cautious,prediction,working_sd,source_wide",predictions)
  | "stress" => some ("family,scenario,unit,pct,multiplier,null_mae,average_mae,cautious_mae,regular_mae,robust_mae",risks)
  | _ => none

end NutriForm.Validation.Reliability
