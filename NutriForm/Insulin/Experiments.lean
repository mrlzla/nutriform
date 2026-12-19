module

public import NutriForm.Insulin.Response

@[expose] public section
namespace NutriForm.Insulin

/-- Optional effective adipose deposition limit. The storage-period insulin
exposure is a separate input from the subsequent clamp insulin concentration. -/
structure Buffer where
  ceiling : Rat
  half : Rat
  exposure : Rat
  deriving Repr, DecidableEq

def Buffer.valid (a : Buffer) : Prop :=
  0 ≤ a.ceiling ∧ 0 < a.half ∧ 0 ≤ a.exposure
instance (a : Buffer) : Decidable a.valid := by unfold Buffer.valid; infer_instance

def Buffer.limit (a : Buffer) := a.ceiling * (a.exposure / (a.exposure + a.half))

def withBuffer (m : Model) (a : Buffer) : Option Model :=
  if a.valid then some { m with storage := { m.storage with dailyLimit := a.limit } }
  else none

/- Synthetic matched clamps. Both have the same glucose infusion requirement. -/
namespace Paired
def scale : FluxScale := ⟨2, 1, 5⟩
def insulin : Rat := 40
def liver : K50 := ⟨80, 40⟩
def muscle : K50 := ⟨20, 80⟩
def hepaticCase := response scale liver insulin
def peripheralCase := response scale muscle insulin
end Paired

/- Brøns et al., J Physiol 2009, Table 2 and Fig. 2 (PMC2697306).
These are joint observations from a crossover, not a pure fat contrast.
Use the same insulin units for both half-response parameters and measurements. -/
namespace Brons
def fastingControl : Rat := 314 / 10  -- pmol/L
def fastingOverfed : Rat := 434 / 10
def reportedHGPRise : Rat := 26       -- percent
def clampRdControl : Rat := 1223 / 100 -- mg/kg fat-free mass/min
def clampRdOverfed : Rat := 1178 / 100
def requiredShift := fastingOverfed / fastingControl

/-- Are a strict HGP increase and nondecreasing fasting insulin guaranteed
by independent, symmetric error budgets? The insulin bound is per arm. -/
def robust (riseError insulinError : Rat) : Bool :=
  decide (0 ≤ riseError ∧ riseError < reportedHGPRise ∧ 0 ≤ insulinError ∧
    fastingControl + insulinError ≤ fastingOverfed - insulinError)

end Brons

/-- Same energy surplus under all three hypothesized tissue drivers. -/
def drivers : List Driver := [.none, .overflow, .total]

def compare (m : Model) (d : Day) (days : Nat) (i : Rat) : Option (List (Driver × Probe)) := do
  drivers.mapM fun driver => do
    let p ← simulate m driver empty [(d, days)] i
    return (driver, p)

end NutriForm.Insulin
