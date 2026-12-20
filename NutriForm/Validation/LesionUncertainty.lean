module
public import NutriForm.Validation.EstimateCheck
public import NutriForm.Validation.LesionTransitions

/-! Six-month binary OCT forecasts with one effective training trial per
    participant within each starting state. -/
namespace NutriForm.Validation.LesionUncertainty
open Artery (Lesion Target Point mean personMeans sq)
open LesionTransitions (Pair pairs)

private def bit (b : Bool) : Float := if b then 1 else 0

private def laterMeans (rows : Array Pair) : Array Float :=
  personMeans (rows.map fun r => Point.mk r.person 0 (bit r.later)) (·.y)

public structure RiskFit where
  observed : Option Float
  predictive : Float
  riskSD : Float
  people : Nat

/-- Jeffreys prior for a Bernoulli risk, updated with a fractional likelihood.
    A participant with fraction f positive contributes p^f (1-p)^(1-f). -/
private def numericalRisk (rows : Array Pair) : RiskFit :=
  let fractions := laterMeans rows
  let a := 0.5 + fractions.sum
  let b := 0.5 + (fractions.map (1 - ·)).sum
  let p := a / (a + b)
  ⟨if fractions.isEmpty then none else some (mean fractions),
    p, (p * (1 - p) / (a + b + 1)).sqrt, fractions.size⟩

/-- Rebuild the fractional success count directly from each person's lesions.
    An empty stratum has the prior mean and variance. -/
@[expose] public def exactRisk (rows : Array Pair) : Rat × Rat := Id.run do
  let ids := (rows.toList.map (·.person)).eraseDups
  let success := (ids.map fun person =>
    let group := rows.filter (·.person == person)
    (group.countP (·.later) : Rat) / group.size).sum
  let n : Rat := ids.length
  let p := (1/2+success)/(1+n)
  return (p,p*(1-p)/(2+n))

@[expose] public def checkRisk (rows : Array Pair) (r : RiskFit) : Option Unit := do
  let (p,v) := exactRisk rows
  guard (0 ≤ p ∧ p ≤ 1)
  let _ ← EstimateCheck.value p r.predictive
  EstimateCheck.root v r.riskSD

public def fitRisk (rows : Array Pair) : Option RiskFit := do
  let r := numericalRisk rows
  let _ ← checkRisk rows r
  return r

private structure Prediction where
  row : Pair
  jeffreys : Float
  transition : Float
  baseline : Float
  usedFallback : Bool

private def scoreLines (label : String) (rows : Array Prediction) : List String := Id.run do
  if rows.isEmpty then return [s!"  {label} has no held-out lesions"]
  let observed := laterMeans (rows.map (·.row))
  let events := (rows.filter (·.row.later)).size
  let fallback := rows.filter (·.usedFallback)
  let fallbackPeople := ((fallback.toList.map (·.row.person)).eraseDups).length
  let header := s!"  {label}, {rows.size} lesions/{observed.size} people, observed positive " ++
    s!"{events}/{rows.size}, participant mean {mean observed}, transition fallback " ++
    s!"{fallback.size} lesions/{fallbackPeople} people"
  let mut out := [header]
  let models : List (String × (Prediction → Float)) :=
    [("Jeffreys", (·.jeffreys)), ("observed transition", (·.transition)),
      ("baseline risk", (·.baseline)), ("persistence", fun r => bit r.row.initial)]
  for (name, predict) in models do
    let points := rows.map fun r => Point.mk r.row.person (predict r) (bit r.row.later)
    let brier := mean (personMeans points fun p => sq (p.x - p.y))
    let predicted := mean (personMeans points (·.x))
    out := out ++ [s!"    {name} Brier {brier}, mean predicted {predicted}"]
  return out

private def evaluate (t : Target) (label : String) (data : Array Lesion) : Option (List String) := do
  let rows ← pairs t data
  let ids := (rows.toList.map (·.person)).eraseDups
  guard (ids.length > 1)
  let mut scored := #[]
  for person in ids do
    let train := rows.filter (·.person != person)
    let test := rows.filter (·.person == person)
    let baseline := mean (laterMeans train)
    let negative ← fitRisk (train.filter (!·.initial))
    let positive ← fitRisk (train.filter (·.initial))
    for row in test do
      let fit := if row.initial then positive else negative
      scored := scored.push ⟨row, fit.predictive, fit.observed.getD baseline, baseline,
        fit.observed.isNone⟩
  let mut out := [label]
  for (present, stateLabel) in [(false, "baseline negative (onset)"), (true, "baseline positive")] do
    let fit ← fitRisk (rows.filter (·.initial == present))
    out := out ++ [s!"  Full data {stateLabel}, people={fit.people}, Jeffreys " ++
      s!"six-month presence risk {fit.predictive}, posterior risk SD {fit.riskSD}"]
  return out ++ scoreLines "All held out" scored ++
    scoreLines "Held out baseline negative (onset)" (scored.filter (!·.row.initial)) ++
    scoreLines "Held out baseline positive" (scored.filter (·.row.initial))

public def report (data : Array Lesion) : Option (List String) := do
  let outcomes := [(Target.immune, "Macrophage presence"), (.rupture, "Visible rupture"),
    (.thrombus, "Visible thrombus")]
  let results ← outcomes.mapM fun (t, label) => evaluate t label data
  return ["Okabe six-month OCT forecasts. Each fold excludes all lesions from one participant.",
    "Each starting state uses a Jeffreys Beta(0.5, 0.5) prior. Each training participant contributes one effective trial, split by their fraction positive at follow-up.",
    "Jeffreys predicts one lesion with the posterior mean. Risk SD describes parameter uncertainty under the fractional likelihood. The model supplies marginal risks only.",
    "Baseline risk averages training participant fractions positive across both starting states. Observed transition averages these fractions within the starting state and uses baseline risk for an empty state. Jeffreys uses the prior in that state.",
    "Brier and calibration means average over lesions within participants, then equally over participants in each reported group."] ++ results.flatten

end NutriForm.Validation.LesionUncertainty
