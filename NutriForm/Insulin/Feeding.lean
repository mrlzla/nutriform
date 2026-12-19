module
public import NutriForm.Insulin.Response

/-! A block of constant daily feeding relative to a maintenance diet.
All energy stores and transfers use kcal. The intervention has a fixed energy
content, of which only the specified net surplus is added to body stores. -/
@[expose] public section
namespace NutriForm.Insulin.Feeding

/-- Grams per day. Mixed sugars are a separate experimental exposure. -/
structure Packet where
  glucose : Rat
  saturated : Rat
  unsaturated : Rat
  sugars : Rat := 0
  deriving Repr, DecidableEq

def Packet.energy (p : Packet) : Rat :=
  4 * (p.glucose + p.sugars) + 9 * (p.saturated + p.unsaturated)

def Packet.valid (p : Packet) : Prop :=
  0 ≤ p.glucose ∧ 0 ≤ p.saturated ∧ 0 ≤ p.unsaturated ∧ 0 ≤ p.sugars ∧ 0 < p.energy
instance (p : Packet) : Decidable p.valid := by unfold Packet.valid; infer_instance

inductive Arm where
  | glucose | saturated | unsaturated | sugars
  deriving Repr, DecidableEq

def Arm.packet (a : Arm) (kcal : Rat) : Packet :=
  match a with
  | .glucose => ⟨kcal / 4, 0, 0, 0⟩
  | .saturated => ⟨0, kcal / 9, 0, 0⟩
  | .unsaturated => ⟨0, 0, kcal / 9, 0⟩
  | .sugars => ⟨0, 0, 0, kcal / 4⟩

/-- Effective secretion into a fixed distribution volume in pmol/L/min.
The input is a glucose-equivalent stimulus, not a blood concentration. -/
structure Pancreas where
  basal : Rat
  reserve : Rat
  halfGrams : Rat
  clearance : Rat
  mixedWeight : Rat
  deriving Repr, DecidableEq

def Pancreas.valid (b : Pancreas) : Prop :=
  0 ≤ b.basal ∧ 0 ≤ b.reserve ∧ 0 < b.halfGrams ∧ 0 < b.clearance ∧
  0 ≤ b.mixedWeight ∧ b.mixedWeight ≤ 1
instance (b : Pancreas) : Decidable b.valid := by unfold Pancreas.valid; infer_instance

def Pancreas.stimulus (b : Pancreas) (p : Packet) := p.glucose + b.mixedWeight * p.sugars

def Pancreas.secretion (b : Pancreas) (g : Rat) :=
  b.basal + b.reserve * (g / (b.halfGrams + g))

def Pancreas.insulin (b : Pancreas) (p : Packet) :=
  b.secretion (b.stimulus p) / b.clearance

def pancreas : Pancreas := ⟨106/10, 212/10, 125, 1/10, 1/2⟩

/-- Lipolysis half-suppression landmark (pmol/L), PMID 1476178.
The release scale and fat-type modification are additional hypotheses. -/
def lipolysis (maximum insulin : Rat) : Rat := maximum * (106 / (106 + insulin))

/-- Fractions of incoming energy routed to liver. The coefficient on released
fat also determines the matching baseline export. -/
structure Routing where
  saturated : Rat
  unsaturated : Rat
  spared : Rat
  dnl : Rat
  released : Rat
  tilt : Rat
  deriving Repr, DecidableEq

def Routing.valid (r : Routing) : Prop :=
  [r.saturated, r.unsaturated, r.spared, r.dnl, r.released].all
    (fun x => decide (0 ≤ x ∧ x ≤ 98/100)) = true ∧ 0 ≤ r.tilt ∧ r.tilt ≤ 1
instance (r : Routing) : Decidable r.valid := by unfold Routing.valid; infer_instance

structure Pools where
  adipose : Rat
  liver : Rat
  muscle : Rat
  deriving Repr, DecidableEq

def Pools.total (s : Pools) := s.adipose + s.liver + s.muscle
def Pools.valid (s : Pools) : Prop := 0 ≤ s.adipose ∧ 0 ≤ s.liver ∧ 0 ≤ s.muscle
instance (s : Pools) : Decidable s.valid := by unfold Pools.valid; infer_instance

/-- Illustrative reference stores in kcal, not measured organ sizes. -/
def baseline : Pools := ⟨80000, 600, 1000⟩

structure Flows where
  secretion : Rat
  insulin : Rat
  released : Rat
  saturated : Rat
  unsaturated : Rat
  dnl : Rat
  spared : Rat
  deriving Repr, DecidableEq

/-- Net substrate partition. Retained carbohydrate either drives de novo
lipogenesis or displaces background fat oxidation at fixed glycogen. -/
def partition (b : Pancreas) (r : Routing) (p : Packet) (surplus : Rat) : Flows :=
  let scale := surplus / p.energy
  let sat := 9 * p.saturated * scale
  let unsat := 9 * p.unsaturated * scale
  let dnl := (4 * p.glucose / 20 + 4 * p.sugars / 10) * scale
  let spared := (4 * p.glucose * (19/20) + 4 * p.sugars * (9/10)) * scale
  let skew := 9 * (p.saturated - p.unsaturated) / p.energy
  let release := lipolysis (200 * (1 + r.tilt * skew)) (b.insulin p)
  ⟨b.secretion (b.stimulus p), b.insulin p, release, sat, unsat, dnl, spared⟩

def Flows.retained (f : Flows) := f.saturated + f.unsaturated + f.dnl + f.spared

/-- Adipose lipolysis is an internal transfer. Re-esterification and export
back to adipose are implicit in the residual. Export offsets basal release. -/
def Flows.liverNet (f : Flows) (r : Routing) : Rat :=
  r.saturated * f.saturated + r.unsaturated * f.unsaturated +
  r.spared * f.spared + r.dnl * f.dnl + r.released * (f.released - 100)

def Flows.muscleNet (f : Flows) : Rat :=
  (f.saturated + f.unsaturated + f.spared) / 100 + (f.released - 100) / 50

def advance (s : Pools) (f : Flows) (r : Routing) (days : Nat) : Pools :=
  let dl := days * f.liverNet r
  let dm := days * f.muscleNet
  ⟨s.adipose + days * f.retained - dl - dm, s.liver + dl, s.muscle + dm⟩

/-- Each organ's own lipid increment shifts its insulin response. Synthetic
elasticity 1/2 relative to its reference store. This bridge is not fitted. -/
def tissueK (s : Pools) : K50 :=
  ⟨referenceK.hepatic * (1 + (s.liver - baseline.liver) / (2 * baseline.liver)),
   referenceK.peripheral * (1 + (s.muscle - baseline.muscle) / (2 * baseline.muscle))⟩

def liverChange (s : Pools) : Rat := 100 * (s.liver - baseline.liver) / baseline.liver

structure Result where
  flows : Flows
  pools : Pools
  k : K50
  clamp : Flux
  deriving Repr, DecidableEq

/-- One block. All daily flows are constant. Reject negative end stores instead
of flooring them and silently violating balance. Clamp insulin is in µU/mL. -/
def feed (b : Pancreas) (r : Routing) (start : Pools) (p : Packet)
    (surplus : Rat) (days : Nat) (clampInsulin : Rat) : Option Result :=
  if b.valid ∧ r.valid ∧ start.valid ∧ p.valid ∧ 0 ≤ surplus ∧ surplus ≤ p.energy ∧
      0 ≤ clampInsulin then
    let f := partition b r p surplus
    let s := advance start f r days
    if s.valid then
      some ⟨f, s, tissueK s, response illustration.fluxScale (tissueK s) clampInsulin⟩
    else none
  else none

end NutriForm.Insulin.Feeding
