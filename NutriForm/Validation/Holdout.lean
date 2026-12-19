module
public import NutriForm.Validation.Training

/-! Evaluation outcomes live downstream of model selection. No fitting function
imports this file. Values are changes in liver fat percentage points. -/
@[expose] public section
namespace NutriForm.Validation
open Insulin.Dynamics

/-- Rosqvist et al. 2014 Table 2 and 2019 Results (Figure 2A). Key by trial
and oil rather than silently aligning independent lists by row number. -/
def outcome (p : Protocol) : Option Rat :=
  match p.trial, p.arm with
  | .lipogain, "palm" => some (56/100)
  | .lipogain, "sunflower" => some (4/100)
  | .lipogain2, "palm" => some (154/100)
  | .lipogain2, "sunflower" => some (-9/100)
  | _, _ => none

def heldOut : Option (List Observation) :=
  evaluation.mapM (fun p => do return ⟨p, ← outcome p⟩)

structure Prediction where
  row : Observation
  fitted : Rat
  original : Rat
  deriving Repr, DecidableEq

def evaluate (p : Settings) (rows : List Observation) (compensation : Rat) :
    Option (List Prediction) :=
  rows.mapM fun row => do
    return ⟨row, ← predict p row.protocol compensation,
      ← predict standard row.protocol compensation⟩

def losses (prediction : Prediction → Rat) (rows : List Prediction) : Loss :=
  rows.foldl (fun l row => l.add (prediction row - row.row.changePP)) {}

/-- Selection and data checks fail closed. No silently dropped infeasible arms. -/
structure Report where
  chosen : Candidate
  fits : List Candidate
  train : List Prediction
  test : List Prediction
  deriving Repr

def validate (compensation : Rat := 0) : Option Report := do
  let fits ← fitGrid compensation
  let chosen ← winner fits
  let test ← heldOut
  guard (!test.isEmpty && !training.isEmpty)
  return ⟨chosen, fits, ← evaluate chosen.params training compensation,
    ← evaluate chosen.params test compensation⟩

def ties (r : Report) : List Candidate :=
  r.fits.filter (fun v => v.loss.squared == r.chosen.loss.squared)

/-- Descriptive profile at a stated increase in training MAE. No distributional
interpretation or assertion of uniqueness beyond the finite grid. -/
def near (r : Report) (tolerance : Rat) : List Candidate :=
  r.fits.filter (fun v => decide (v.loss.absolute ≤
    r.chosen.loss.absolute + tolerance * r.chosen.loss.count))

end NutriForm.Validation

namespace NutriForm.Validation

/-- Secondary, leave-one-study-out analysis. Exclude every arm in a study
before fitting. The primary train/test split is unchanged. -/
def excluding (id : Trial) (rs : List Observation) : List Observation :=
  rs.filter (fun row => decide (row.protocol.trial ≠ id))

def onlyStudy (id : Trial) (rs : List Observation) : List Observation :=
  rs.filter (fun row => decide (row.protocol.trial = id))

structure Fold where
  id : Trial
  chosen : Candidate
  predictions : List Prediction

def crossValidate (compensation : Rat := 0) : Option (List Fold) := do
  let data := training ++ (← heldOut)
  [Trial.luukkonen, .lipogain, .lipogain2].mapM fun id => do
    let c ← winner (← trainOn (excluding id data) compensation)
    let target := onlyStudy id data
    guard (!target.isEmpty)
    return ⟨id,c, ← evaluate c.params target compensation⟩

/-- Observational identifiability on the finite grid is about the full
training vector, not just equality of aggregate loss. -/
def equivalent (r : Report) (c : Candidate) (compensation : Rat) : Bool :=
  training.all fun row =>
    predict c.params row.protocol compensation ==
      predict r.chosen.params row.protocol compensation

end NutriForm.Validation
