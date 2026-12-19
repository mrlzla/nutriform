module
public import NutriForm.Questions

/-! Claim-level decisions. Efficacy, association, forecast accuracy and
    preference are distinct questions. An effect margin is in the record's
    units. Extra discrepancy is a user scenario, never an estimated error. -/
@[expose] public section
namespace NutriForm.ClaimEvaluation
open Evidence

inductive Outcome where
  | event | marker | weight | skin
  deriving Repr, DecidableEq

inductive Policy where
  | report | randomized | clinical
  deriving Repr, DecidableEq

inductive Direction where
  | lower | higher
  deriving Repr, DecidableEq

structure Entry where
  record : Record
  outcome : Outcome
  cohort : String
  deriving Repr, DecidableEq

structure Request where
  scope : Scope
  direction : Direction
  policy : Policy := .report
  margin : Rat := 0
  extra : Rat := 0
  deriving Repr, DecidableEq

inductive Status where
  | supports | fallsShort | uncertain | pointOnly
  | scopeGap | designGap | outcomeGap | invalid
  deriving Repr, DecidableEq

structure Decision where
  status : Status
  /-- Distance in the requested direction from the null, before the margin. -/
  shift : Option Rat := none
  /-- Published contrast interval after orienting and widening. -/
  band : Option Interval := none
  deriving Repr, DecidableEq

def Entry.valid (a : Entry) : Bool :=
  a.record.valid && !a.cohort.trimAscii.isEmpty

def Request.orient (q : Request) (v : Rat) : Rat :=
  if q.direction == .higher then v - q.scope.scale.nullValue else q.scope.scale.nullValue - v

def Request.widen (q : Request) (i : Interval) : Interval :=
  let a := q.orient i.lower
  let b := q.orient i.upper
  ⟨min a b - q.extra, max a b + q.extra⟩

def decideBand (i : Interval) (margin : Rat) : Status :=
  if margin < i.lower then .supports
  else if i.upper < margin then .fallsShort
  else .uncertain

/-- Only a reported contrast interval can earn a directional decision.
    An observational report stays observational. A clinical request requires
    randomized evidence on disease events, including mortality. -/
def evaluate (a : Entry) (q : Request) : Decision :=
  if !a.valid || q.extra < 0 || q.margin < 0 then {status := .invalid}
  else if a.record.scope != q.scope then {status := .scopeGap}
  else if q.policy != .report && a.record.source.design == .cohort then {status := .designGap}
  else if q.policy == .clinical && a.outcome != .event then {status := .outcomeGap}
  else
    let shift := some (q.orient a.record.estimate.value)
    match a.record.ci95 with
    | none => {status := .pointOnly, shift}
    | some ci =>
      let band := q.widen ci
      {status := decideBand band q.margin, shift, band := some band}

/-- No endpoint or population fallback. Multiple matches stay separate and
    no claim is decided by counting correlated studies. -/
def query (library : List Entry) (q : Request) : List (String × Decision) :=
  (library.filter (fun a => a.record.scope == q.scope)).map fun a =>
    (a.record.id, evaluate a q)

def Status.label : Status → String
  | .supports => "interval supports the requested direction and margin"
  | .fallsShort => "interval falls short of the requested margin"
  | .uncertain => "interval touches or crosses the requested margin"
  | .pointOnly => "point estimate only, no contrast interval entered"
  | .scopeGap => "no exact match for this scope"
  | .designGap => "observational evidence cannot answer this randomized question"
  | .outcomeGap => "this outcome cannot answer a clinical event question"
  | .invalid => "invalid comparison or negative margin or error"

def Outcome.label : Outcome → String
  | .marker => "biomarker"
  | .weight => "body weight"
  | .event => "clinical event"
  | .skin => "skin response"

/-- Default direction is specified as a question before evaluation. -/
structure Probe where
  id : String
  direction : Direction := .lower
  deriving Repr, DecidableEq

structure Guide where
  topic : Topic
  answer : String
  probes : List Probe
  missing : String
  context : List (String × String)
  deriving Repr

end NutriForm.ClaimEvaluation
