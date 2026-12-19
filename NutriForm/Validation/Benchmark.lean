module
public import Std

/-! Common study-level scoring for paired predictions. A row is an arm or
contrast, and repeated arms from one study share a single unit of weight. -/
@[expose] public section
namespace NutriForm.Validation.Benchmark

structure Row where
  study : String
  arm : String
  observed : Rat
  baseline : Rat
  predicted : Rat
  low : Rat
  high : Rat
  deriving Repr, DecidableEq

structure Suite where
  name : String
  endpoint : String
  unit : String
  baselineName : String
  mechanismName : String
  train : List Row
  test : List Row
  assumptions : String
  deriving Repr

def Row.valid (r : Row) : Bool :=
  !(r.study.toList.all Char.isWhitespace) && !(r.arm.toList.all Char.isWhitespace) &&
  r.low ≤ r.predicted && r.predicted ≤ r.high

def studies (rs : List Row) := (rs.map Row.study).eraseDups

def Suite.valid (s : Suite) : Bool :=
  let rows := s.train ++ s.test
  let keys := rows.map fun r => (r.study,r.arm)
  !s.train.isEmpty && !s.test.isEmpty && rows.all Row.valid &&
    keys.eraseDups.length == rows.length &&
    !(studies s.train).any (studies s.test).contains &&
    [s.name,s.endpoint,s.unit,s.baselineName,s.mechanismName,s.assumptions].all
      (fun a => !(a.toList.all Char.isWhitespace))

def Row.baseError (r : Row) := (r.baseline-r.observed).abs
def Row.error (r : Row) := (r.predicted-r.observed).abs
def Row.bestError (r : Row) := max 0 (max (r.low-r.observed) (r.observed-r.high))
def Row.worstError (r : Row) := max (r.low-r.observed).abs (r.high-r.observed).abs

structure Scores where
  nStudies : Nat
  nRows : Nat
  baseline : Rat
  model : Rat
  lower : Rat
  upper : Rat
  wins : Nat
  deriving Repr, DecidableEq

def score (rows : List Row) : Option Scores := do
  guard (!rows.isEmpty && rows.all Row.valid)
  let groups := (studies rows).map fun id => rows.filter (·.study == id)
  let within := fun (f : Row → Rat) (xs : List Row) => (xs.map f).sum / xs.length
  let across := fun f => (groups.map (within f)).sum / groups.length
  let wins := groups.filter fun g => within Row.error g < within Row.baseError g
  return ⟨groups.length,rows.length,across Row.baseError,across Row.error,
    across Row.bestError,across Row.worstError,wins.length⟩

def assess (s : Suite) : Option (Scores × Scores) := do
  guard s.valid
  return (← score s.train,← score s.test)

/-- Conservative error bounds conditional on the supplied scenario intervals.
They are outer bounds when arm predictions share parameters. -/
def Scores.conclusion (s : Scores) : String :=
  if s.upper < s.baseline then "lower error across supplied bounds"
  else if s.lower > s.baseline then "higher error across supplied bounds"
  else if s.model < s.baseline then "lower at center only"
  else if s.model > s.baseline then "higher at center only"
  else "tied at center"

end NutriForm.Validation.Benchmark
