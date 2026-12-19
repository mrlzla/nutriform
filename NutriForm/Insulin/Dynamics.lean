module
public import NutriForm.Insulin.Feeding

/-! A six-hour step with explicit carbohydrate, lipid and VLDL energy stores.
All flows are kcal/step unless marked otherwise. Coefficients are illustrative.
The older constant-flow model remains available for comparisons. -/
@[expose] public section
namespace NutriForm.Insulin.Dynamics
open Feeding

structure Settings where
  glycogenCap : Rat := 2000
  exportFraction : Rat := 1/24
  exportLimit : Rat := 40
  clearance : Rat := 1/2
  feedback : Rat := 2
  adaptation : Rat := 1/4
  -- Marginal liver delivery per unit above the reference fat intake.
  satDelivery : Rat := 8/100
  unsatDelivery : Rat := 4/100
  -- Context multipliers. Both are one for the original protocol.
  hepaticResponse : Rat := 1
  peripheralResponse : Rat := 1
  contraction : Rat := 0 -- additional glucose use target within the expenditure budget
  deriving Repr, DecidableEq

def standard : Settings := {}

def Settings.valid (p : Settings) : Prop :=
  0 ≤ p.glycogenCap ∧ 0 ≤ p.exportFraction ∧ p.exportFraction ≤ 1 ∧
  0 ≤ p.exportLimit ∧ 0 ≤ p.clearance ∧ p.clearance ≤ 1 ∧ 0 ≤ p.feedback ∧
  0 ≤ p.adaptation ∧ p.adaptation ≤ 1 ∧
  0 ≤ p.satDelivery ∧ p.satDelivery ≤ 1 ∧ 0 ≤ p.unsatDelivery ∧ p.unsatDelivery ≤ 1 ∧
  0 < p.hepaticResponse ∧ 0 < p.peripheralResponse ∧ 0 ≤ p.contraction
instance (p : Settings) : Decidable p.valid := by unfold Settings.valid; infer_instance

structure State where
  lipid : Pools
  vldl : Rat
  glycogen : Rat
  glucose : Rat
  insulin : Rat   -- effective signal, pmol/L
  preference : Rat -- slowly adapting carbohydrate oxidation target
  deriving Repr, DecidableEq

def reference : State := ⟨baseline, 50, 1200, 40, 106, 250⟩

def State.total (s : State) := s.lipid.total + s.vldl + s.glycogen + s.glucose

def State.valid (s : State) (p : Settings) : Prop :=
  s.lipid.valid ∧ 0 ≤ s.vldl ∧ 0 ≤ s.glycogen ∧ s.glycogen ≤ p.glycogenCap ∧
  0 ≤ s.glucose ∧ 0 ≤ s.insulin ∧ 0 ≤ s.preference
instance (s : State) (p : Settings) : Decidable (s.valid p) := by
  unfold State.valid
  infer_instance

structure Input where
  carb : Rat
  sat : Rat
  unsat : Rat
  demand : Rat
  deriving Repr, DecidableEq

def Input.fat (u : Input) := u.sat + u.unsat
def Input.net (u : Input) := u.carb + u.fat - u.demand
def Input.valid (u : Input) : Prop :=
  0 ≤ u.carb ∧ 0 ≤ u.sat ∧ 0 ≤ u.unsat ∧ 0 ≤ u.demand
instance (u : Input) : Decidable u.valid := by unfold Input.valid; infer_instance

/-- Four equal steps a day. Protein and its oxidation are outside this ledger. -/
def fromDaily (carbGrams satGrams unsatGrams demand : Rat) : Input :=
  ⟨carbGrams, 9 * satGrams / 4, 9 * unsatGrams / 4, demand / 4⟩

def maintenance : Input := ⟨250, 125, 125, 500⟩

/-- Round controller signals to 0.001 to bound denominator growth. Actual energy
transfers are debited and credited at exactly the same rational amount. -/
def grid (x : Rat) : Rat := ((1000 * x + 1/2).floor : Int) / (1000 : Rat)

def bounded (limit x : Rat) : Rat := min limit (max 0 x)

/-- A proportional glucose response with finite reserve. The insulin state
relaxes halfway toward the new secretion/clearance target each step. -/
def secretion (p : Settings) (g : Rat) : Rat :=
  bounded (pancreas.basal + pancreas.reserve)
    (pancreas.basal * (1 + p.feedback * (g - reference.glucose) / reference.glucose))

def insulinNext (p : Settings) (s : State) : Rat :=
  grid ((s.insulin + secretion p s.glucose / pancreas.clearance) / 2)

def hepaticExport (p : Settings) (liver : Rat) : Rat :=
  bounded (min liver p.exportLimit) (grid (liver * p.exportFraction))

structure CarbFlux where
  insulin : Rat
  preference : Rat
  release : Rat
  uptake : Rat
  oxidized : Rat
  dnl : Rat
  deriving Repr, DecidableEq

def CarbFlux.beforeDNL (c : CarbFlux) (s : State) :=
  s.glycogen - c.release + c.uptake - c.oxidized

/-- Insulin inhibits glycogen release and promotes uptake. The slow oxidation
target follows intake. The current glycogen deviation adds faster compensation. -/
def carbohydrate (p : Settings) (s : State) (u : Input) : CarbFlux :=
  let k := tissueK s.lipid
  let i := insulinNext p s
  let h := 106 * k.hepatic / (referenceK.hepatic * p.hepaticResponse)
  let release := bounded s.glycogen (grid (50 * h / (h + i)))
  let action := grid (i * referenceK.peripheral * p.peripheralResponse / k.peripheral)
  let uptake := bounded (s.glucose + u.carb + release)
    (grid (275 + 9/10 * (u.carb - 250) + (s.glucose - 40) + (action - 106)/4 + p.contraction / 5))
  let pref := grid (s.preference + p.adaptation * (u.carb - s.preference))
  let target := grid (pref + (s.glycogen - reference.glycogen)/8 + (action - 106)/4 + p.contraction)
  let available := s.glycogen - release + uptake
  let burn := bounded (min u.demand available) target
  ⟨i, pref, release, uptake, burn, max 0 (available - burn - p.glycogenCap)⟩

structure LipidFlux where
  exportTG : Rat
  cleared : Rat
  mobilized : Rat
  liverIn : Rat
  muscleIn : Rat
  liverOx : Rat
  muscleOx : Rat
  otherOx : Rat
  restored : Rat
  deriving Repr, DecidableEq

def LipidFlux.oxidized (f : LipidFlux) := f.liverOx + f.muscleOx + f.otherOx

/-- Oxidation draws on each tissue at most once. VLDL clearance comes from
the opening pool. Newly exported lipid remains in circulation until a later step. -/
def turnover (p : Settings) (s : State) (u : Input) (c : CarbFlux) : LipidFlux :=
  let out := hepaticExport p s.lipid.liver
  let clear := bounded s.vldl (grid (s.vldl * p.clearance))
  let release := bounded s.lipid.adipose (grid (lipolysis 200 c.insulin))
  let intoL := max 0 (grid (15 + p.satDelivery * (u.sat - 125) +
    p.unsatDelivery * (u.unsat - 125) + 15 * release / 100))
  let intoM := grid ((6 * u.fat + 10 * release) / 100)
  let fatNeed := u.demand - c.oxidized
  let lo := bounded (min fatNeed (s.lipid.liver - out)) (grid (s.lipid.liver * fatNeed / 30000))
  let mo := bounded (min (fatNeed - lo) s.lipid.muscle) (grid (s.lipid.muscle * fatNeed / 10000))
  let rest := fatNeed - lo - mo
  let need := intoL + intoM + rest - u.fat - clear
  let mobilized := max release need
  ⟨out, clear, mobilized, intoL, intoM, lo, mo, rest, mobilized - need⟩

def advance (s : State) (u : Input) (c : CarbFlux) (f : LipidFlux) : State :=
  { lipid := ⟨s.lipid.adipose - f.mobilized + f.restored,
              s.lipid.liver - f.exportTG - f.liverOx + f.liverIn + c.dnl,
              s.lipid.muscle - f.muscleOx + f.muscleIn⟩
    vldl := s.vldl - f.cleared + f.exportTG
    glycogen := c.beforeDNL s - c.dnl
    glucose := s.glucose + u.carb + c.release - c.uptake
    insulin := c.insulin
    preference := c.preference }

structure Frame where
  state : State
  carb : CarbFlux
  fat : LipidFlux
  deriving Repr, DecidableEq

/-- Reject infeasible demand instead of clipping the energy deficit. -/
def step (p : Settings) (s : State) (u : Input) : Option Frame :=
  if p.valid ∧ s.valid p ∧ u.valid then
    let c := carbohydrate p s u
    let f := turnover p s u c
    let t := advance s u c f
    if f.mobilized ≤ s.lipid.adipose ∧ t.valid p then some ⟨t,c,f⟩ else none
  else none

/-- Final state and cumulative flows over all supplied six-hour inputs. -/
structure Summary where
  state : State
  carbOx : Rat := 0
  fatOx : Rat := 0
  dnl : Rat := 0
  exported : Rat := 0
  cleared : Rat := 0
  mobilized : Rat := 0
  glycogenRelease : Rat := 0
  deriving Repr, DecidableEq

def accumulate (p : Settings) (t : Summary) (u : Input) : Option Summary := do
  let x ← step p t.state u
  return { state := x.state
           carbOx := t.carbOx + x.carb.oxidized
           fatOx := t.fatOx + x.fat.oxidized
           dnl := t.dnl + x.carb.dnl
           exported := t.exported + x.fat.exportTG
           cleared := t.cleared + x.fat.cleared
           mobilized := t.mobilized + x.fat.mobilized
           glycogenRelease := t.glycogenRelease + x.carb.release }

def run (p : Settings) (s : State) (inputs : List Input) : Option Summary :=
  if p.valid ∧ s.valid p then inputs.foldlM (accumulate p) { state := s }
  else none

def days (n : Nat) (u : Input) := List.replicate (4*n) u

/-- External clamp readout. It transfers no energy into the trajectory. -/
def clamp (s : State) := response illustration.fluxScale (tissueK s.lipid) 40

end NutriForm.Insulin.Dynamics
