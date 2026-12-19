module
public import Std

/-! Energy accounting between clamp experiments. All pools are tracked increments in kcal.
    Expenditure is total expenditure including any thermogenesis or adaptation. -/
@[expose] public section
namespace NutriForm.Insulin

structure Stores where
  adipose : Rat
  other : Rat
  deriving Repr, DecidableEq

def Stores.total (s : Stores) := s.adipose + s.other

def empty : Stores := ⟨0, 0⟩

/-- Capacity is the maximum tracked adipose increment, in kcal. The effective
daily limit applies to net deposition, in kcal/day. -/
structure Storage where
  capacity : Rat
  dailyLimit : Rat
  deriving Repr, DecidableEq

def Storage.valid (m : Storage) : Prop := 0 ≤ m.capacity ∧ 0 ≤ m.dailyLimit
instance (m : Storage) : Decidable m.valid := by unfold Storage.valid; infer_instance

def Stores.valid (s : Stores) (m : Storage) : Prop :=
  0 ≤ s.adipose ∧ s.adipose ≤ m.capacity ∧ 0 ≤ s.other
instance (s : Stores) (m : Storage) : Decidable (s.valid m) := by
  unfold Stores.valid
  infer_instance

structure Day where
  intake : Rat
  expenditure : Rat
  deriving Repr, DecidableEq

def Day.net (d : Day) := d.intake - d.expenditure

/-- For a deficit, use other energy first. The model never silently borrows
from an untracked reserve. For a surplus, fill available adipose space first. -/
def allocate (m : Storage) (s : Stores) (net limit : Rat) : Stores :=
  if 0 ≤ net then
    let deposit := min net (min limit (m.capacity - s.adipose))
    ⟨s.adipose + deposit, s.other + (net - deposit)⟩
  else
    ⟨s.adipose + min 0 (s.other + net), max 0 (s.other + net)⟩

/-- One homogeneous block with fixed daily intake, expenditure and deposition limit. -/
def period (m : Storage) (s : Stores) (d : Day) (days : Nat) : Option Stores :=
  let net := (days : Rat) * d.net
  if m.valid ∧ s.valid m ∧ 0 ≤ d.intake ∧ 0 ≤ d.expenditure ∧ 0 ≤ s.total + net then
    some (allocate m s net ((days : Rat) * m.dailyLimit))
  else none

def step (m : Storage) (s : Stores) (d : Day) := period m s d 1

/-- A list of homogeneous blocks can model changing intakes and recovery. -/
def run (m : Storage) (start : Stores) (plan : List (Day × Nat)) : Option Stores :=
  if m.valid ∧ start.valid m then
    plan.foldlM (fun s block => period m s block.1 block.2) start
  else none

def planNet (plan : List (Day × Nat)) : Rat :=
  (plan.map fun p => (p.2 : Rat) * p.1.net).sum

end NutriForm.Insulin
