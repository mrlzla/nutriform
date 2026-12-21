module
public import NutriForm.Numbers
meta import NutriForm.Numbers
public import NutriForm.Validation.Interactions
meta import NutriForm.Validation.Interactions

/-! Published meal-order crossover contrasts for glucose iAUC. Meal components
    and endpoint windows remain matched within each contrast. -/
public section
namespace NutriForm.Validation.MealSequence

inductive Order where
  | cThenVP | cThenVThenP | cThenPThenV | vpThenC | vThenPC | pThenVC | vThenPThenC | pThenVThenC
  | vThenCThenP | pThenCThenV | cvThenP | cpThenV | together
  deriving Repr, DecidableEq

def Order.label : Order → String
  | .cThenVP => "c-v+p"
  | .cThenVThenP => "c-v-p"
  | .cThenPThenV => "c-p-v"
  | .vpThenC => "v+p-c"
  | .vThenPC => "v-p+c"
  | .pThenVC => "p-v+c"
  | .vThenPThenC => "v-p-c"
  | .pThenVThenC => "p-v-c"
  | .vThenCThenP => "v-c-p"
  | .pThenCThenV => "p-c-v"
  | .cvThenP => "v+c-p"
  | .cpThenV => "p+c-v"
  | .together => "v+p+c"

private def orders : List Order :=
  [.cThenVP, .cThenVThenP, .cThenPThenV, .vpThenC, .vThenPC, .pThenVC, .vThenPThenC, .pThenVThenC,
   .vThenCThenP, .pThenCThenV, .cvThenP, .cpThenV, .together]

def Order.parse (input : String) : Option Order :=
  let groups := input.toLower.splitOn "-"
  let canonical := fun (gs : List String) => gs.map fun g => (g.splitOn "+").mergeSort (· ≤ ·)
  orders.find? fun o => canonical (o.label.splitOn "-") == canonical groups

/-- The order of vegetables and protein relative to the first carbohydrate
    course. Ties use half the score of a preceding course. -/
def Order.features : Order → Rat × Rat
  | .cThenVP | .cThenVThenP | .cThenPThenV => (0, 0)
  | .vpThenC | .vThenPThenC | .pThenVThenC => (1, 1)
  | .vThenPC => (1, 1/2)
  | .pThenVC => (1/2, 1)
  | .vThenCThenP => (1, 0)
  | .pThenCThenV => (0, 1)
  | .cvThenP => (1/2, 0)
  | .cpThenV => (0, 1/2)
  | .together => (1/2, 1/2)

structure Arm where
  order : Order
  meanIAUC : Rat
  deriving Repr, DecidableEq

structure Study where
  id : String
  lab : String
  minutes : Nat
  reference : Arm
  candidates : List Arm
  exactOrderKnown : Bool
  deriving Repr

/-- All values are published arm means in the source's native unit.
    Ratios cancel the unit within each study. -/
def studies : List Study :=
  -- Imai 2023 Table 2, both meals consumed over 20 minutes.
  [⟨"imai_2023", "kyoto", 120, ⟨.cThenPThenV, 140⟩, [⟨.vThenPThenC, 68⟩], true⟩,
   -- Lee 2021 Table 3. Combine the two BMI strata using their sample counts.
   ⟨"lee_2021", "imu", 120, ⟨.cThenVP, (14*272.4 + 17*193.2)/31⟩,
     [⟨.vpThenC, (14*122.0 + 17*113.6)/31⟩,
      ⟨.together, (14*206.2 + 17*160.1)/31⟩], true⟩,
   -- Sun et al. PATTERN manuscript Table 1, same design at both windows.
   ⟨"pattern_2020", "singapore", 120, ⟨.cThenVP, 238.37⟩,
     [⟨.vThenPC, 150.74⟩, ⟨.pThenVC, 127.08⟩, ⟨.vThenPThenC, 127.38⟩, ⟨.together, 168.46⟩], true⟩,
   ⟨"pattern_2020", "singapore", 180, ⟨.cThenVP, 260.76⟩,
     [⟨.vThenPC, 190.58⟩, ⟨.pThenVC, 178.11⟩, ⟨.vThenPThenC, 178.42⟩, ⟨.together, 198.83⟩], true⟩,
   -- Shukla 2017 Table 2. The together condition was a divided sandwich meal.
   ⟨"shukla_2017", "cornell", 180, ⟨.cThenVP, 6703.5⟩, [⟨.vpThenC, 3124.7⟩, ⟨.together, 5587.1⟩], true⟩,
   -- Shukla 2019 Results. One participant missed the vegetable-first arm.
   ⟨"shukla_2019", "cornell", 180, ⟨.cThenVP, 187.8⟩, [⟨.vpThenC, 114.9⟩, ⟨.vThenPC, 143.8⟩], true⟩,
   -- Touhamy et al. establish carbohydrate first or last at breakfast, but do
   -- not give the internal vegetable/protein order. Use equivalent features.
   ⟨"touhamy_2025", "cornell", 180, ⟨.cThenVP, 8112.0⟩, [⟨.vpThenC, 4053.8⟩], false⟩]

/-- Independent transfer checks for a fixed-period crossover and from blood
    sampling to interstitial CGM. Neither source contributes to fitting. -/
def external : List (String × Study) :=
  [("fixed_period_check",
     ⟨"shukla_2015", "cornell", 120, ⟨.cThenVP, 7545.0⟩, [⟨.vpThenC, 2001.5⟩], true⟩),
   ("cgm_transfer", ⟨"choi_2026", "ewha", 120, ⟨.cThenPThenV, 149.28⟩,
     [⟨.vThenPThenC, 82.53⟩, ⟨.together, 102.65⟩], true⟩),
   ("cgm_transfer", ⟨"choi_2026", "ewha", 180, ⟨.cThenPThenV, 185.16⟩,
     [⟨.vThenPThenC, 146.63⟩, ⟨.together, 148.59⟩], true⟩)]

structure Model where
  vegetable : Rat
  protein : Rat
  deriving Repr, DecidableEq

def Model.factor (m : Model) (order : Order) : Rat :=
  let (v, p) := order.features
  1 + m.vegetable * v + m.protein * p

def Model.delta (m : Model) (reference candidate : Order) : Option Rat := do
  let r := m.factor reference
  let c := m.factor candidate
  guard (0 < r && 0 < c)
  return 100 * (c/r - 1)

private def observed (reference candidate : Arm) : Rat :=
  100 * (candidate.meanIAUC/reference.meanIAUC - 1)

private def Study.valid (s : Study) : Bool :=
  (s.minutes == 120 || s.minutes == 180) && !s.candidates.isEmpty &&
    s.reference.meanIAUC > 0 && s.candidates.all (fun c => c.meanIAUC > 0) &&
    let orders := (s.reference :: s.candidates).map Arm.order
    orders.eraseDups.length == orders.length

structure Equation where
  vegetable : Rat
  protein : Rat
  response : Rat
  weight : Rat

def Equation.design (e : Equation) (split : Bool) : List Rat :=
  if split then [e.vegetable, e.protein] else [e.vegetable + e.protein]

@[expose] def Equation.residual (e : Equation) (m : Model) : Rat :=
  e.vegetable * m.vegetable + e.protein * m.protein - e.response

/-- Cross-multiplying each observed ratio produces a linear residual.
    Every study contributes total weight one within a window. -/
def equations (source : List Study) : List Equation := source.flatMap fun s =>
  let (rv, rp) := s.reference.order.features
  let weight := 1 / (s.candidates.length : Rat)
  s.candidates.map fun c =>
    let (cv, cp) := c.order.features
    let ratio := c.meanIAUC/s.reference.meanIAUC
    ⟨cv - ratio * rv, cp - ratio * rp, ratio - 1, weight⟩

@[expose] def moment (rows : List Equation) (m : Model) (feature : Equation → Rat) : Rat :=
  (rows.map fun e => e.weight * feature e * e.residual m).sum

/-- Check the exact weighted normal equations for the chosen coefficient space. -/
@[expose] def normal (split : Bool) (rows : List Equation) (m : Model) : Bool :=
  let v := moment rows m Equation.vegetable
  let p := moment rows m Equation.protein
  if split then v == 0 && p == 0 else v + p == 0 && m.vegetable == m.protein

private def decodeModel (split : Bool) (coefficients : List Rat) : Option Model :=
  match split, coefficients with
  | false, [b] => some ⟨b, b⟩
  | true, [v, p] => some ⟨v, p⟩
  | _, _ => none

def fit (split : Bool) (source : List Study) : Option Model := do
  let first ← source.head?
  guard (source.all fun s => s.valid && s.minutes == first.minutes)
  guard ((source.map Study.id).eraseDups.length == source.length)
  let eqs := equations source
  let b ← Interactions.weightedLS (eqs.map (·.design split))
    (eqs.map (·.response)) (eqs.map (·.weight))
  let m ← decodeModel split b
  guard (eqs.all (0 ≤ ·.weight))
  guard (normal split eqs m)
  guard (orders.all (fun order => m.factor order > 0))
  return m

private theorem passedGuard {ok : Bool} {a : Unit} (h : (guard ok : Option Unit) = some a) :
    ok = true := by
  cases ok <;> simp [guard] at *

theorem fit_checks {split : Bool} {source : List Study} {m : Model} (h : fit split source = some m) :
    (∀ e ∈ equations source, 0 ≤ e.weight) ∧ normal split (equations source) m = true := by
  simp only [fit, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,_,_,_,_,_,_,_,_,_,_,weights,_,stationary,_,_,rfl⟩ := h
  exact ⟨by simpa only [List.all_eq_true, decide_eq_true_eq] using passedGuard weights,
    passedGuard stationary⟩

private def fitModels (source : List Study) : Option (List (String × Model)) := do
  let pooled ← fit false source
  let split := fit true source
  return [("no_order", ⟨0, 0⟩), ("pooled_precedence", pooled),
    (if split.isSome then "separate_precedence" else "separate_precedence_pooled_fallback",
      split.getD pooled)]

private def decimal (r : Rat) : String := toString (CLI.ratToFloat r)

private def record (analysis : String) (s : Study) (c : Arm) (name : String) (y : Rat) : String :=
  let actual := observed s.reference c
  let reference := if s.exactOrderKnown then s.reference.order.label else "carb-first"
  let candidate := if s.exactOrderKnown then c.order.label else "carb-last"
  String.intercalate "," [analysis, s.id, toString s.minutes, reference, candidate, name, decimal actual, decimal y, decimal (y - actual).abs]

def scoreStudy (analysis : String) (s : Study) (train : List Study) :
    Option (List String × List Rat) := do
  guard (s.valid && train.all (fun source => source.id != s.id && source.minutes == s.minutes))
  let models ← fitModels train
  let rows ← models.mapM fun (name, m) => do
    let predictions ← s.candidates.mapM (fun c => m.delta s.reference.order c.order)
    let errors := List.zipWith (fun c y => (y - observed s.reference c).abs) s.candidates predictions
    let lines := List.zipWith (fun c y => record analysis s c name y) s.candidates predictions
    return (lines, errors.sum / s.candidates.length)
  return (rows.flatMap Prod.fst, rows.map Prod.snd)

/-- A scored holdout never contributes a source row to its own fit, and all
training trials use the held-out endpoint window. -/
theorem scoreStudy_excludes {analysis : String} {heldOut : Study} {train : List Study}
    {scores : List String × List Rat} (h : scoreStudy analysis heldOut train = some scores) :
    ∀ s ∈ train, s.id ≠ heldOut.id ∧ s.minutes = heldOut.minutes := by
  simp only [scoreStudy, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,guarded,_,_,_⟩ := h
  have selected := passedGuard guarded
  simpa using (Bool.and_eq_true_iff.mp selected).2

/-- Other order pairs share the same held-out arm means. Keep their errors out
    of the main carb-first score, which has one contrast per candidate. -/
private def alternativePairs (study : Study) : List Study :=
  let rec pairs : List Arm → List Study
    | reference :: candidate :: rest =>
      {study with reference, candidates := candidate :: rest} :: pairs (candidate :: rest)
    | _ => []
  pairs study.candidates

private def benchmark : Option (List String) := do
  let rotation ← [false, true].mapM fun byLab => do
    let analysis := if byLab then "laboratory_excluded" else "study_excluded"
    let key := if byLab then Study.lab else Study.id
    let groups ← [120, 180].mapM fun minutes => do
      let sameWindow := studies.filter (·.minutes == minutes)
      let training := fun heldOut => sameWindow.filter (fun t => key t != key heldOut)
      let rows ← sameWindow.mapM fun heldOut => scoreStudy analysis heldOut (training heldOut)
      let alternatives ← if byLab then pure [] else do
        sameWindow.mapM fun heldOut => do
          (alternativePairs heldOut).mapM fun pair =>
            (·.1) <$> scoreStudy "study_excluded_other_pairs" pair (training heldOut)
      let totals := rows.foldl (fun acc r => List.zipWith (· + ·) acc r.2) [0, 0, 0]
      let modelNames := ["no_order", "pooled_precedence", "separate_with_fallback"]
      let summaries := List.zipWith (fun name total =>
        s!"{analysis}_summary,all,{minutes},,,{name},,,{decimal (total / rows.length)}") modelNames totals
      return rows.flatMap Prod.fst ++ summaries ++ alternatives.flatten.flatten
    return groups.flatten
  let transfer ← external.mapM fun (analysis, trial) =>
    (·.1) <$> scoreStudy analysis trial (studies.filter (·.minutes == trial.minutes))
  return rotation.flatten ++ transfer.flatten

def run : IO UInt32 := do
  let some rows := benchmark | do
    IO.eprintln "Meal sequence benchmark failed its fit or data checks."
    return 1
  IO.println "analysis,study,window_min,reference_order,candidate_order,model,observed_pct,predicted_pct,absolute_error_pp"
  for line in rows do IO.println line
  return 0

private def scenarioHelp : String :=
  "Usage: nutriform personal sequence WINDOW_MIN REFERENCE_ORDER CANDIDATE_ORDER\n" ++
  "Use 120 or 180 and V (vegetables), P (protein), C (carbohydrate). " ++
  "Use + within one course and - between courses. Choose a pair measured in a matched blood-sampling trial."

structure Scenario where
  pooledPct : Rat
  separatePct : Rat
  supportingStudies : List String
  observedMinPct : Rat
  observedMaxPct : Rat
  deriving Repr

def predict (minutes : Nat) (reference candidate : Order) : Option Scenario := do
  guard (reference != candidate)
  let source := studies.filter (·.minutes == minutes)
  let support := source.filterMap fun s => do
    guard s.exactOrderKnown
    let arms := s.reference :: s.candidates
    let r ← arms.find? (·.order == reference)
    let c ← arms.find? (·.order == candidate)
    return (s.id, observed r c)
  let first ← support.head?
  let actuals := support.map Prod.snd
  let pooled ← fit false source
  let separate ← fit true source
  return ⟨← pooled.delta reference candidate, ← separate.delta reference candidate,
    support.map Prod.fst, actuals.foldl min first.2, actuals.foldl max first.2⟩

def scenario (args : List String) : IO UInt32 := do
  let [window, left, right] := args | do
    IO.eprintln scenarioHelp
    return 2
  let some (minutes, reference, candidate, p) := (do
    let minutes ← window.toNat?
    let reference ← Order.parse left
    let candidate ← Order.parse right
    let p ← predict minutes reference candidate
    return (minutes, reference, candidate, p)) | do
      IO.eprintln scenarioHelp
      return 2
  IO.println "window_min,reference_order,candidate_order,pooled_change_pct,separate_change_pct,observed_min_pct,observed_max_pct,supporting_studies"
  IO.println (String.intercalate "," [toString minutes, reference.label, candidate.label,
    decimal p.pooledPct, decimal p.separatePct, decimal p.observedMinPct, decimal p.observedMaxPct,
    String.intercalate ";" p.supportingStudies])
  IO.eprintln "Trial-average change in glucose iAUC when meal contents are matched. The two estimates show model sensitivity."
  return 0

#guard (Order.parse "C-P+V") == some .cThenVP
#guard (Order.parse "v-v-c").isNone
#guard (predict 180 .cThenVP .pThenVThenC).isNone
#guard (predict 150 .cThenVP .vThenPC).isNone
#guard (predict 180 .cThenVP .vThenPC).isSome
#guard (predict 120 .cThenPThenV .together).isNone
#guard (studies.head?.bind fun s => scoreStudy "" s [s]).isNone
#guard benchmark.isSome

end NutriForm.Validation.MealSequence
