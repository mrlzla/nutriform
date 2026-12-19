module
public import NutriForm.Insulin.Adipose
public import NutriForm.Insulin.Protein
public import NutriForm.Insulin.Ketones
public import NutriForm.Insulin.Cholesterol
public import NutriForm.Macros

/-! A six-hour accounting experiment. Nitrogen and apoB are not caloric
pools. Only amino-acid energy that has left the gut/tissue ledger can be
oxidized or routed to gluconeogenesis. Plasma BHB is never a flux input. -/
@[expose] public section
namespace NutriForm.Insulin.WholeDiet

structure Diet where
  macros : Macros.Intake
  saturated : Rat
  mono : Rat
  poly : Rat
  deriving Repr, DecidableEq

def Diet.valid (d : Diet) : Bool :=
  decide d.macros.Nonnegative && 0 < d.macros.energy && 0 ≤ d.saturated &&
  0 ≤ d.mono && 0 ≤ d.poly && d.saturated + d.mono + d.poly ≤ d.macros.fat

def Diet.shares (d : Diet) : Cholesterol.FatEnergy :=
  let factor := 900/d.macros.energy
  ⟨factor*d.saturated,factor*d.mono,factor*d.poly⟩

structure Scenario where
  demandDaily : Rat
  depot : Adipose.Settings
  processed : Rat := 1
  fatToKetones : Rat := 0
  aminoToGlucose : Rat := 0
  ketoneUse : Rat := 1
  deriving Repr

def Scenario.valid (p : Scenario) :=
  0 < p.demandDaily && [p.processed,p.fatToKetones,p.aminoToGlucose,p.ketoneUse].all
    (fun x => 0 ≤ x && x ≤ 1)

structure State where
  fat : Adipose.State := {}
  nitrogen : Protein.State := ⟨0,0,0,0,0⟩
  ketoneEnergy : Rat := 0
  deriving Repr

/-- 6.25 g protein/g nitrogen × 4 kcal/g protein. Only unspent substrate
counts toward stored energy. In this experiment tissue nitrogen stays fixed. -/
def State.total (s : State) : Rat :=
  s.fat.body.total + 25*(s.nitrogen.gut+s.nitrogen.body) + s.ketoneEnergy

structure Frame where
  state : State
  adipose : Adipose.Frame
  routed : Ketones.Step
  aminoOxidized : Rat
  deriving Repr

/-- Neutral net protein retention. The daily N-balance fit is an independent
readout. The protein counter records nitrogen elimination, not caloric loss. -/
def process (p : Scenario) (s : State) (d : Diet) : Option Protein.State :=
  let intake := Protein.nitrogenGrams (d.macros.protein/4)
  let a := (s.nitrogen.gut+intake)*p.processed
  Protein.step s.nitrogen ⟨intake,a,0,0,0,a⟩

def route (p : Scenario) (s : State) (d : Diet) (n : Protein.State) : Ketones.Step :=
  let f := 9*d.macros.fat/4
  let aa := 25*(n.excreted-s.nitrogen.excreted)
  let ket := f*p.fatToKetones
  Ketones.step ⟨f,aa,s.ketoneEnergy,0⟩
    ⟨ket,aa*p.aminoToGlucose,1,1,(s.ketoneEnergy+ket)*p.ketoneUse,0⟩

def remaining (p : Scenario) (d : Diet) (r : Ketones.Step) : Dynamics.Input :=
  let f := r.pools.fattyAcidKcal
  let sat := f*d.saturated/d.macros.fat
  ⟨d.macros.carbohydrate+r.pools.glucoseKcal, sat, f-sat,
   p.demandDaily/4-r.ketoneOxidationKcal-r.pools.precursorsKcal-r.conversionLossKcal⟩

/-- Four equal servings per day. Reject demand oversubscription. Non-SFA
lipid enters the existing residual fat channel. -/
def step (p : Scenario) (s : State) (d : Diet) : Option Frame := do
  guard (d.valid && p.valid && 0 ≤ s.ketoneEnergy)
  let n ← process p s d
  let r := route p s d n
  let a ← Adipose.step Dynamics.standard p.depot s.fat (remaining p d r)
  return ⟨⟨a.state,n,r.pools.ketonesKcal⟩,a,r,r.pools.precursorsKcal⟩

/-- An hourly lipoprotein substep repeated six times. These are normalized
particle counts and remain separate from the fatty-acid energy ledger. -/
def particles (r : Cholesterol.Rates) (x : Cholesterol.Pools) : Option Cholesterol.Pools :=
  (List.range 6).foldlM (fun y _ => do return (← Cholesterol.step r y (1/24)).pools) x

end NutriForm.Insulin.WholeDiet
