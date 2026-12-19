module

public import NutriForm.Checker

@[expose] public section
namespace NutriForm.Evidence

inductive Topic where
  | insulin | cardiovascular | sunlight | meat | plants | macros | keto
  deriving Repr, DecidableEq

def topics : List Topic :=
  [.insulin, .cardiovascular, .sunlight, .meat, .plants, .macros, .keto]

inductive Design where
  | trial | crossover | trialReview | cohort
  deriving Repr, DecidableEq

inductive Scale where
  | riskRatio | hazardRatio | rateRatio | meanRatio
  | percent | percentagePoints | mgDL | mmolL | nmolL | kg
  deriving Repr, DecidableEq

def Scale.isRatio : Scale → Bool
  | .riskRatio | .hazardRatio | .rateRatio | .meanRatio => true
  | _ => false

def Scale.nullValue (s : Scale) : Rat := if s.isRatio then 1 else 0

def Scale.unit : Scale → String
  | .riskRatio => "RR"
  | .hazardRatio => "HR"
  | .rateRatio => "rate ratio"
  | .meanRatio => "ratio of means"
  | .percent => "%"
  | .percentagePoints => "percentage points"
  | .mmolL => "mmol/L"
  | .mgDL => "mg/dL"
  | .nmolL => "nmol/L"
  | .kg => "kg"

/-- Exact scope matching is deliberately conservative. A changed endpoint, reference
arm, duration, population or scale needs an explicit new argument. -/
structure Scope where
  population : String
  intervention : String
  comparator : String
  duration : String
  endpoint : String
  scale : Scale
  deriving Repr, DecidableEq

structure Source where
  design : Design
  url : String
  locator : String
  deriving Repr, DecidableEq

/-- Some publications report an adjusted contrast. Others give two rounded means.
The latter support arithmetic on the displayed means only. -/
inductive Estimate where
  | published (value : Rat)
  | subtract (first second : Rat)
  deriving Repr, DecidableEq

def Estimate.value : Estimate → Rat
  | .published x => x
  | .subtract a b => a - b

structure Record where
  id : String
  topic : Topic
  source : Source
  scope : Scope
  estimate : Estimate
  ci95 : Option Interval := none
  note : String := ""
  deriving Repr, DecidableEq

def Record.valid (r : Record) : Bool :=
  let v := r.estimate.value
  let positive := fun x : Rat => !r.scope.scale.isRatio || decide (0 < x)
  !r.id.isEmpty && r.source.url.startsWith "https://" && !r.source.locator.isEmpty &&
    [r.scope.population, r.scope.intervention, r.scope.comparator, r.scope.duration,
      r.scope.endpoint].all (fun s => !s.isEmpty) &&
    positive v && (match r.estimate with
      | .subtract .. => !r.scope.scale.isRatio
      | .published _ => true) &&
    (match r.ci95 with
      | none => true
      | some i => positive i.lower && decide (i.lower ≤ v ∧ v ≤ i.upper))

/-- The kinds of statements the evidence engine can assess. A confidence interval
is a published object. It never becomes an assumed error bound automatically. -/
inductive Target where
  | displayed
  | confidenceRange
  | randomizedReport
  | sensitivity (absoluteError : Rat)
  deriving Repr, DecidableEq

structure Claim where
  scope : Scope
  target : Target
  threshold : Rat
  deriving Repr, DecidableEq

inductive Gap where
  | invalidRecord | scopeMismatch | noInterval | observational | negativeError
  deriving Repr, DecidableEq

/-- An assignment query is about the study's randomized comparison, with no
extrapolation to adherence, a different endpoint, or an individual's response. -/
def assessRange (r : Record) (q : Claim) : Except Gap Interval :=
  if r.valid = true then
    if r.scope = q.scope then
      let v := r.estimate.value
      match q.target with
      | .displayed => .ok ⟨v,v⟩
      | .randomizedReport =>
        if r.source.design = .cohort then .error .observational else .ok ⟨v,v⟩
      | .confidenceRange =>
        match r.ci95 with
        | some i => .ok i
        | none => .error .noInterval
      | .sensitivity e =>
        if e < 0 then .error .negativeError
        else .ok ⟨if r.scope.scale.isRatio then max 0 (v-e) else v-e, v+e⟩
    else .error .scopeMismatch
  else .error .invalidRecord

def assess (r : Record) (q : Claim) : Except Gap Verdict :=
  (assessRange r q).map fun i => classify (some i) q.threshold

/-- Find matching records without implicitly pooling trials or counting a review
and its individual trials as independent. -/
def matching (rs : List Record) (q : Claim) : List Record :=
  rs.filter (fun r => decide (r.scope = q.scope))

/-- Reports at zero difference or ratio one. Strict separation from the null is
distinct from a point estimate on either side of the null. -/
inductive Position where
  | below | overlaps | above
  deriving Repr, DecidableEq

def position (i : Interval) (t : Rat) : Position :=
  if i.upper < t then .below else if t < i.lower then .above else .overlaps

def Record.point (r : Record) : Position :=
  position ⟨r.estimate.value, r.estimate.value⟩ r.scope.scale.nullValue

def Record.intervalPosition (r : Record) : Option Position :=
  r.ci95.map (fun i => position i r.scope.scale.nullValue)

end NutriForm.Evidence
