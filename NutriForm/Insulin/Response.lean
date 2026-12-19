module
public import NutriForm.Insulin.Storage

/-! Two tissue responses to imposed insulin at fixed glucose. The glucose fluxes
are probe readouts in mg/kg/min, not additional inputs to the energy ledger. -/
@[expose] public section
namespace NutriForm.Insulin

/-- Competing assumptions about which stored increment impairs insulin action. -/
inductive Driver where
  | none | overflow | total
  deriving Repr, DecidableEq

def Driver.signal (driver : Driver) (s : Stores) : Rat :=
  match driver with
  | .none => 0
  | .overflow => s.other
  | .total => s.total

/-- Half-response insulin concentrations in µU/mL. Higher means less sensitive. -/
structure K50 where
  hepatic : Rat
  peripheral : Rat
  deriving Repr, DecidableEq

def K50.valid (k : K50) : Prop := 0 < k.hepatic ∧ 0 < k.peripheral
instance (k : K50) : Decidable k.valid := by unfold K50.valid; infer_instance

/-- Each gain is a fractional shift of half-response per 1,000 kcal of signal. -/
structure Coupling where
  liverGain : Rat
  peripheralGain : Rat
  deriving Repr, DecidableEq

def Coupling.valid (c : Coupling) : Prop := 0 ≤ c.liverGain ∧ 0 ≤ c.peripheralGain
instance (c : Coupling) : Decidable c.valid := by unfold Coupling.valid; infer_instance

def shift (base : K50) (c : Coupling) (signal : Rat) : K50 :=
  ⟨base.hepatic * (1 + c.liverGain * signal / 1000),
   base.peripheral * (1 + c.peripheralGain * signal / 1000)⟩

structure FluxScale where
  maxProduction : Rat
  basalDisposal : Rat
  stimulatedReserve : Rat
  deriving Repr, DecidableEq

def FluxScale.valid (f : FluxScale) : Prop :=
  0 < f.maxProduction ∧ 0 ≤ f.basalDisposal ∧ 0 < f.stimulatedReserve
instance (f : FluxScale) : Decidable f.valid := by unfold FluxScale.valid; infer_instance

/-- Linear suppression with a floor at zero, and saturable peripheral activation. -/
def liverFraction (k i : Rat) : Rat := max 0 (1 - i / (2 * k))
def activation (k i : Rat) : Rat := i * i / (i * i + k * k)

structure Flux where
  production : Rat
  disposal : Rat
  deriving Repr, DecidableEq

/-- A negative value would require glucose removal to keep the pool constant. -/
def Flux.required (f : Flux) : Rat := f.disposal - f.production
def Flux.net (f : Flux) (infusion : Rat) : Rat := infusion + f.production - f.disposal

def response (f : FluxScale) (k : K50) (i : Rat) : Flux :=
  ⟨f.maxProduction * liverFraction k.hepatic i,
   f.basalDisposal + f.stimulatedReserve * activation k.peripheral i⟩

structure Model where
  storage : Storage
  referenceK : K50
  gain : Coupling
  fluxScale : FluxScale
  deriving Repr, DecidableEq

def Model.valid (m : Model) : Prop :=
  m.storage.valid ∧ m.referenceK.valid ∧ m.gain.valid ∧ m.fluxScale.valid
instance (m : Model) : Decidable m.valid := by unfold Model.valid; infer_instance

structure Probe where
  stores : Stores
  signal : Rat
  k : K50
  flux : Flux
  deriving Repr, DecidableEq

def probe (m : Model) (driver : Driver) (s : Stores) (i : Rat) : Option Probe :=
  if m.valid ∧ s.valid m.storage ∧ 0 ≤ i then
    let x := driver.signal s
    let k := shift m.referenceK m.gain x
    some ⟨s, x, k, response m.fluxScale k i⟩
  else none

def simulate (m : Model) (driver : Driver) (start : Stores)
    (plan : List (Day × Nat)) (i : Rat) : Option Probe := do
  let s ← run m.storage start plan
  probe m driver s i

/-- Rizza et al. (1981) abstract, PMID 7018254, half-maximal concentrations.
Only these two constants come from that study. The coupling and stores are synthetic. -/
def referenceK : K50 := ⟨29, 55⟩

def illustration : Model := ⟨⟨2000, 400⟩, referenceK, ⟨1, 1/2⟩, ⟨2, 1, 19/2⟩⟩

end NutriForm.Insulin
