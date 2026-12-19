module
public import NutriForm.Insulin.Dynamics
public import NutriForm.Insulin.Calibration

/-! Retrospective experiment. This module has the training outcomes and the
evaluation protocols. It deliberately has no evaluation outcomes. -/
@[expose] public section
namespace NutriForm.Validation
open Insulin.Dynamics
open Insulin.Feeding

inductive Trial where
  | luukkonen | lipogain | lipogain2
  deriving Repr, DecidableEq

structure Protocol where
  trial : Trial
  arm : String
  duration : Nat
  extraFat : Rat
  extraCarb : Rat
  satFraction : Rat
  startingPct : Rat
  deriving Repr, DecidableEq

/-- Controlled comparison on a common maintenance background. Compensation is
a scenario fraction of nonprotein supplement energy offset by extra expenditure. -/
def Protocol.input (x : Protocol) (compensation : Rat) : Input :=
  ⟨250 + x.extraCarb/4, 125 + x.extraFat*x.satFraction/4,
   125 + x.extraFat*(1-x.satFraction)/4, 500 + compensation*(x.extraFat+x.extraCarb)/4⟩

/-- Relative change in the modeled pool times the published baseline percentage.
This is a measurement assumption, not a conversion between MRI and MRS. -/
def predict (p : Settings) (x : Protocol) (compensation : Rat := 0) : Option Rat := do
  guard (0 ≤ compensation ∧ compensation ≤ 1)
  let t ← Insulin.Dynamics.run p reference (days x.duration (x.input compensation))
  return x.startingPct * liverChange t.state.lipid / 100

structure Observation where
  protocol : Protocol
  changePP : Rat
  deriving Repr, DecidableEq

-- Luukkonen et al. 2018, Study Design and Results. Changes in absolute
-- percentage points computed from displayed before/after group means.
def training : List Observation :=
  [⟨⟨.luukkonen,"SAT",21,1000,0,Luukkonen.satShare,49/10⟩, (76-49)/10⟩,
   ⟨⟨.luukkonen,"UNSAT",21,1000,0,Luukkonen.unsatShare,48/10⟩, (55-48)/10⟩,
   ⟨⟨.luukkonen,"sugars",21,0,1000,0,43/10⟩, (57-43)/10⟩]

-- LIPOGAIN Table 1 measured 53.5% and 10.7% SFA in the two oils.
-- Both trials used 51:44 fat:carbohydrate energy shares in the muffins.
def muffins (trial : Trial) (duration : Nat) (fatKcal beforePalm beforeSun : Rat) :
    List Protocol :=
  [⟨trial,"palm",duration,fatKcal,fatKcal*44/51,535/1000,beforePalm⟩,
   ⟨trial,"sunflower",duration,fatKcal,fatKcal*44/51,107/1000,beforeSun⟩]

def evaluation : List Protocol :=
  muffins .lipogain 49 (750*51/100) (96/100) (75/100) ++
  muffins .lipogain2 56 (40*9) (146/100) (202/100)

structure Loss where
  absolute : Rat := 0
  squared : Rat := 0
  signed : Rat := 0
  count : Nat := 0
  deriving Repr, DecidableEq

def Loss.add (l : Loss) (err : Rat) : Loss :=
  ⟨l.absolute + max err (-err), l.squared + err*err, l.signed + err, l.count + 1⟩

def score (p : Settings) (protocols : List Observation) (compensation : Rat := 0) :
    Option Loss :=
  protocols.foldlM (fun (l : Loss) row => do
    let y ← predict p row.protocol compensation
    return l.add (y - row.changePP)) ({} : Loss)

structure Candidate where
  params : Settings
  loss : Loss
  deriving Repr, DecidableEq

/-- 7 × 7 routing grid crossed with two VLDL clearance values. A tie favors
the original clearance and then lower routing parameters. No holdout-based tie break. -/
def gridValues : List Rat := [0,2/100,4/100,6/100,8/100,10/100,12/100]

def candidates : List Settings := [standard.clearance, (1/4 : Rat)].flatMap fun c =>
  gridValues.flatMap fun s => gridValues.map fun u =>
    {standard with satDelivery := s, unsatDelivery := u, clearance := c}

def trainOn (observations : List Observation) (compensation : Rat) : Option (List Candidate) := do
  guard (!observations.isEmpty)
  candidates.mapM fun p => do
    let l ← score p observations compensation
    return ⟨p,l⟩

def fitGrid (compensation : Rat := 0) : Option (List Candidate) :=
  trainOn training compensation

def choose (a b : Candidate) : Candidate :=
  if b.loss.squared < a.loss.squared then b else a

def winner : List Candidate → Option Candidate
  | [] => none
  | a :: rest => some (rest.foldl choose a)

def fit (compensation : Rat := 0) : Option Candidate := do
  winner (← fitGrid compensation)

def forecasts (c : Candidate) (compensation : Rat := 0) : Option (List Rat) :=
  evaluation.mapM (fun row => predict c.params row compensation)

end NutriForm.Validation
