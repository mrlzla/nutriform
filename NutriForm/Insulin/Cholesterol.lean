module

public import NutriForm.Numbers

@[expose] public section
namespace NutriForm.Insulin.Cholesterol

/-- Shares of total dietary energy in percentage points. The PUFA evidence here
largely concerns linoleic-acid-rich substitutions. -/
structure FatEnergy where
  saturated : Rat
  monounsaturated : Rat
  polyunsaturated : Rat
  deriving Repr, DecidableEq

def FatEnergy.total (diet : FatEnergy) : Rat :=
  diet.saturated + diet.monounsaturated + diet.polyunsaturated

def FatEnergy.valid (diet : FatEnergy) : Prop :=
  0 ≤ diet.saturated ∧ 0 ≤ diet.monounsaturated ∧ 0 ≤ diet.polyunsaturated ∧ diet.total ≤ 100

instance (diet : FatEnergy) : Decidable diet.valid := by
  unfold FatEnergy.valid
  infer_instance

def exchangePresent (a b : FatEnergy) : Prop :=
  a = b ∨
    ((a.saturated < b.saturated ∨ a.monounsaturated < b.monounsaturated ∨
      a.polyunsaturated < b.polyunsaturated) ∧
     (a.saturated > b.saturated ∨ a.monounsaturated > b.monounsaturated ∨
      a.polyunsaturated > b.polyunsaturated))

instance (a b : FatEnergy) : Decidable (exchangePresent a b) := by
  unfold exchangePresent
  infer_instance

/-- Bounds for comparing nearby diets. The 1.5-point allowance accommodates
small discrepancies in reported achieved fatty-acid shares. Total energy
matching is a condition of the comparison. -/
def comparable (reference candidate : FatEnergy) : Prop :=
  reference.valid ∧ candidate.valid ∧ exchangePresent reference candidate ∧
  (reference.total - candidate.total).abs ≤ 3/2 ∧
  (reference.saturated - candidate.saturated).abs ≤ 12 ∧
  (reference.monounsaturated - candidate.monounsaturated).abs ≤ 12 ∧
  (reference.polyunsaturated - candidate.polyunsaturated).abs ≤ 12

instance (reference candidate : FatEnergy) : Decidable (comparable reference candidate) := by
  unfold comparable
  infer_instance

namespace Calibration

-- DIVAS 16-week target compositions. The reported -11.3 and -13.6 are
-- differences in percentage changes. Normalize each arm to its own start
-- before dividing by the SFA arm's 1.098 response factor.
def reference : FatEnergy := ⟨17, 11, 4⟩
def mufa : FatEnergy := ⟨9, 19, 4⟩
def pufa : FatEnergy := ⟨9, 13, 10⟩
def sfaResponse : Rat := 1 + 98/1000
def mufaLdlRatio : Rat := (sfaResponse - 113/1000) / sfaResponse
def pufaLdlRatio : Rat := (sfaResponse - 136/1000) / sfaResponse

-- Drouin-Chartier et al., Tables 1 and 3. Use the reported relative reduction
-- in LDL apoB-100 production per point of added total PUFA.
def productionSlope : Rat := (101/1000) / (118/10 - 45/10)

/-- Fit clearance conditional on the tracer production slope. -/
def mufaClearanceSlope : Rat := (1 / mufaLdlRatio - 1) / 8

def pufaClearanceSlope : Rat :=
  ((1 - productionSlope * 6) / pufaLdlRatio - 1 - 2 * mufaClearanceSlope) / 6

end Calibration

/-- Steady-state LDL production and total clearance, relative to the reference.
The receptor component is the residual after fixing background clearance. -/
structure DietRatios where
  production : Rat
  clearance : Rat
  deriving Repr

/-- Remove the common component of any mismatch in total fatty acid shares.
This is the orthogonal projection onto the constant-total exchange plane. -/
def coordinates (x : FatEnergy) : Rat × Rat :=
  let discrepancy := (x.total - Calibration.reference.total)/3
  (x.monounsaturated - Calibration.reference.monounsaturated - discrepancy,
   x.polyunsaturated - Calibration.reference.polyunsaturated - discrepancy)

/-- Every diet has levels relative to one fixed origin. Applying an exchange
and then reversing it must not change the starting concentration. -/
def levels (x : FatEnergy) (k m p : Rat) : DietRatios :=
  let (dm,dp) := coordinates x
  ⟨1-k*dp,1+m*dm+p*dp⟩

def calibrated (x : FatEnergy) : DietRatios :=
  levels x Calibration.productionSlope Calibration.mufaClearanceSlope Calibration.pufaClearanceSlope

def DietRatios.positive (r : DietRatios) : Bool := 0 < r.production && 0 < r.clearance

def dietRatios (reference candidate : FatEnergy) : DietRatios :=
  let a := calibrated reference
  let b := calibrated candidate
  ⟨b.production / a.production, b.clearance / a.clearance⟩

structure Forecast where
  ldlC : Rat
  change : Rat
  lowChange : Rat
  highChange : Rat
  deriving Repr

/-- Steady-state LDL-C proxy in mmol/L, scaled by the supplied reference LDL-C.
The envelope varies the effect size by ±25% as a sensitivity scenario. -/
def forecast (baselineLdl : Rat) (reference candidate : FatEnergy) : Option Forecast := do
  guard (0 < baselineLdl ∧ comparable reference candidate)
  guard ((calibrated reference).positive && (calibrated candidate).positive)
  let ratios := dietRatios reference candidate
  let change := baselineLdl * (ratios.production / ratios.clearance - 1)
  return ⟨baselineLdl + change, change, change - change.abs / 4, change + change.abs / 4⟩

/-- ApoB-100 pools in common units normalized to reference steady-state LDL apoB. -/
structure Pools where
  vldl : Rat
  idl : Rat
  ldl : Rat
  deriving Repr, DecidableEq

def Pools.total (p : Pools) : Rat := p.vldl + p.idl + p.ldl

/-- Rates are per day and conditional routing fractions are dimensionless. -/
structure Rates where
  hepaticSecretion : Rat
  vldlExit : Rat
  idlExit : Rat
  vldlToIdl : Rat
  vldlToLdl : Rat
  idlToLdl : Rat
  receptorClearance : Rat
  backgroundClearance : Rat
  deriving Repr

def Rates.ldlClearance (r : Rates) : Rat := r.receptorClearance + r.backgroundClearance

/-- Reference apoB rates use rounded tracer estimates. The background share
of LDL clearance is an explicit modeling assumption. -/
def referenceRates : Rates :=
  let vi : Rat := 485/1000
  let vl : Rat := 335/1000
  let il : Rat := 265/1000
  let ldlExit : Rat := 37/100
  ⟨ldlExit / (vl + vi * il), 779/100, 205/10, vi, vl, il, ldlExit * (3/4), ldlExit / 4⟩

/-- Apply fat substitution to the LDL-directed fraction of precursor exits and
the receptor clearance component. The direct remainder clears from plasma. -/
def ratesFor (reference candidate : FatEnergy) : Option Rates := do
  guard (comparable reference candidate)
  guard ((calibrated reference).positive && (calibrated candidate).positive)
  let r := referenceRates
  let d := dietRatios reference candidate
  let result := {r with
    vldlToLdl := r.vldlToLdl * d.production
    idlToLdl := r.idlToLdl * d.production
    receptorClearance := r.ldlClearance * d.clearance - r.backgroundClearance}
  guard (result.vldlToLdl + result.vldlToIdl ≤ 1 ∧ result.idlToLdl ≤ 1 ∧
    0 ≤ result.receptorClearance)
  return result

/-- Positive-rate equilibrium of the three-pool apoB model. -/
def steadyPools (r : Rates) : Pools :=
  ⟨r.hepaticSecretion / r.vldlExit,
   r.hepaticSecretion * r.vldlToIdl / r.idlExit,
   r.hepaticSecretion * (r.vldlToLdl + r.vldlToIdl * r.idlToLdl) / r.ldlClearance⟩

structure Step where
  pools : Pools
  secreted : Rat
  cleared : Rat
  ldlProduced : Rat
  receptorCleared : Rat
  deriving Repr

/-- One explicit time step. Validate donor outflows and routing for the supplied
rates and time step. Newly produced apoB enters its receiving pool after outflows. -/
def step (r : Rates) (p : Pools) (days : Rat) : Option Step := do
  guard (0 ≤ days ∧ 0 ≤ p.vldl ∧ 0 ≤ p.idl ∧ 0 ≤ p.ldl ∧ 0 ≤ r.hepaticSecretion ∧
    0 ≤ r.vldlExit ∧ 0 ≤ r.idlExit ∧ 0 ≤ r.backgroundClearance ∧ 0 ≤ r.receptorClearance ∧
    0 ≤ r.vldlToIdl ∧ 0 ≤ r.vldlToLdl ∧ r.vldlToIdl + r.vldlToLdl ≤ 1 ∧
    0 ≤ r.idlToLdl ∧ r.idlToLdl ≤ 1 ∧
    days * r.vldlExit ≤ 1 ∧ days * r.idlExit ≤ 1 ∧ days * r.ldlClearance ≤ 1)
  let secretion := days * r.hepaticSecretion
  let vExit := days * r.vldlExit * p.vldl
  let iExit := days * r.idlExit * p.idl
  let receptor := days * r.receptorClearance * p.ldl
  let background := days * r.backgroundClearance * p.ldl
  let vi := vExit * r.vldlToIdl
  let vl := vExit * r.vldlToLdl
  let il := iExit * r.idlToLdl
  return ⟨⟨p.vldl - vExit + secretion, p.idl - iExit + vi,
           p.ldl - receptor - background + vl + il⟩,
          secretion, (vExit - vi - vl) + (iExit - il) + receptor + background, vl + il, receptor⟩

end NutriForm.Insulin.Cholesterol
