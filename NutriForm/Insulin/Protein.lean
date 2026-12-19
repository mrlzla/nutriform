module

public import NutriForm.Numbers

@[expose] public section

namespace NutriForm.Protein

/-- Nitrogen ledger in grams of nitrogen. All quantities are absolute, with
losses kept as cumulative counters so the complete budget can be audited. -/
structure State where
  gut : Rat
  freeAmino : Rat
  tissue : Rat
  fecal : Rat
  excreted : Rat
  deriving Repr, DecidableEq

def State.total (state : State) : Rat :=
  state.gut + state.freeAmino + state.tissue + state.fecal + state.excreted

def State.body (state : State) : Rat := state.freeAmino + state.tissue

def State.Valid (state : State) : Prop :=
  0 ≤ state.gut ∧ 0 ≤ state.freeAmino ∧ 0 ≤ state.tissue ∧
  0 ≤ state.fecal ∧ 0 ≤ state.excreted

/-- Gram flows over one caller-chosen interval, all in grams of nitrogen.
Excretion is an aggregate net transfer out of the free amino nitrogen pool. -/
structure Flows where
  intake : Rat
  absorbed : Rat
  unabsorbed : Rat
  breakdown : Rat
  synthesis : Rat
  excretion : Rat
  deriving Repr, DecidableEq

def Flows.Valid (flows : Flows) (state : State) : Prop :=
  (0 ≤ flows.intake ∧ 0 ≤ flows.absorbed ∧ 0 ≤ flows.unabsorbed ∧
    0 ≤ flows.breakdown ∧ 0 ≤ flows.synthesis ∧ 0 ≤ flows.excretion) ∧
  flows.absorbed + flows.unabsorbed ≤ state.gut + flows.intake ∧
  flows.breakdown ≤ state.tissue ∧
  flows.synthesis + flows.excretion ≤ state.freeAmino + flows.absorbed + flows.breakdown

instance (state : State) : Decidable state.Valid := by
  unfold State.Valid
  infer_instance

instance (flows : Flows) (state : State) : Decidable (flows.Valid state) := by
  unfold Flows.Valid
  infer_instance

/-- Resolve absorption and tissue breakdown before synthesis and excretion.
Reject invalid flows and states instead of silently resizing a transfer. -/
def step (state : State) (flows : Flows) : Option State :=
  if _ : state.Valid ∧ flows.Valid state then
    some ⟨state.gut + flows.intake - (flows.absorbed + flows.unabsorbed),
      state.freeAmino + flows.absorbed + flows.breakdown - (flows.synthesis + flows.excretion),
      state.tissue - flows.breakdown + flows.synthesis,
      state.fecal + flows.unabsorbed, state.excreted + flows.excretion⟩
  else none

/-- Conventional 6.25 protein-to-nitrogen mass conversion, for scenario use. -/
def nitrogenGrams (proteinGrams : Rat) : Rat := proteinGrams * (4/25)

/-- Fractions over a single step. For repeated steps, use fractions
appropriate to each interval length and protein source. -/
structure Fractions where
  gutProcessing : Rat
  absorption : Rat
  breakdown : Rat
  synthesis : Rat
  excretion : Rat
  deriving Repr

/-- Apply caller-supplied scenario fractions in [0,1]. Excretion is a
fraction of amino nitrogen remaining after synthesis. The calibrated whey
FSR is a separate endpoint, so it is never used as a whole-body synthesis
fraction here. -/
def stepFractions (state : State) (intakeProteinGrams : Rat) (fractions : Fractions) :
    Option State := do
  let rates := [fractions.gutProcessing, fractions.absorption, fractions.breakdown,
    fractions.synthesis, fractions.excretion]
  guard (rates.all fun rate => 0 ≤ rate && rate ≤ 1)
  let intake := nitrogenGrams intakeProteinGrams
  let processed := (state.gut + intake) * fractions.gutProcessing
  let absorbed := processed * fractions.absorption
  let breakdown := state.tissue * fractions.breakdown
  let available := state.freeAmino + absorbed + breakdown
  let synthesis := available * fractions.synthesis
  let excretion := (available - synthesis) * fractions.excretion
  step state ⟨intake, absorbed, processed - absorbed, breakdown, synthesis, excretion⟩

-- Witard et al. (2014), abstract. Values are reconstructed from rounded group means.
def calibrationZero : Rat := 41/1000
def calibrationTwenty : Rat := calibrationZero * (149/100)
def calibrationForty : Rat := calibrationZero * (156/100)

/-- Half-response dose and amplitude of the saturating interpolation.
Solves A*20/(K+20)=y20-y0 and A*40/(K+40)=y40-y0. -/
def halfDose : Rat :=
  let gainTwenty := calibrationTwenty - calibrationZero
  let gainForty := calibrationForty - calibrationZero
  40 * (gainForty - gainTwenty) / (2 * gainTwenty - gainForty)

def amplitude : Rat := (calibrationTwenty - calibrationZero) * (halfDose + 20) / 20

/-- Mathematical interpolation. The supported public meal range is checked
by `mealFSR`. Output is myofibrillar fractional synthesis rate in %/h. -/
def saturatingFSR (grams : Rat) : Rat :=
  calibrationZero + amplitude * grams / (halfDose + grams)

def mealFSR (wheyGrams : Rat) : Option Rat :=
  if 0 ≤ wheyGrams ∧ wheyGrams ≤ 40 then some (saturatingFSR wheyGrams) else none

/-- Equal servings of the daily whey input, returning the same one-serving acute
endpoint. Meal count is a divisor and carries no prediction of meal interactions. -/
def dailyMealFSR (wheyGramsPerDay : Rat) (meals : Nat) : Option Rat :=
  if meals = 0 then none else mealFSR (wheyGramsPerDay / meals)

namespace NitrogenBalance

/-- Apparent whole-day balance and dietary intake, both in mg N/kg body mass/day. -/
structure Observation where
  arm : String
  intake : Rat
  balance : Rat
  deriving Repr

-- Campbell et al. (2008), Table 2, untrimmed subgroup means.
def calibration : List Observation :=
  [⟨"younger men, low", 87, -4⟩, ⟨"younger men, middle", 120, 12⟩,
   ⟨"younger men, high", 153, 29⟩, ⟨"younger women, low", 85, -8⟩,
   ⟨"younger women, middle", 121, 11⟩, ⟨"younger women, high", 160, 30⟩,
   ⟨"older men, low", 85, -11⟩, ⟨"older men, middle", 127, 16⟩,
   ⟨"older men, high", 161, 24⟩, ⟨"older women, low", 84, 3⟩,
   ⟨"older women, middle", 121, 9⟩, ⟨"older women, high", 171, 45⟩]

def meanIntake : Rat := (calibration.map Observation.intake).sum / calibration.length
def meanBalance : Rat := (calibration.map Observation.balance).sum / calibration.length

/-- Ordinary least squares on the published means, giving each row equal weight. -/
def slope : Rat :=
  (calibration.map (fun row => (row.intake - meanIntake) * (row.balance - meanBalance))).sum /
    (calibration.map (fun row => (row.intake - meanIntake) * (row.intake - meanIntake))).sum

def fitted (intakeMg : Rat) : Rat := meanBalance + slope * (intakeMg - meanIntake)

end NitrogenBalance

/-- Protocol-specific apparent balance in mg N/kg body mass/day, given daily
protein in g/kg body mass. Support is the measured intake span of calibration. -/
def dailyNitrogenBalance (proteinPerKg : Rat) : Option Rat :=
  let intakeMg := nitrogenGrams proteinPerKg * 1000
  if 84 ≤ intakeMg ∧ intakeMg ≤ 171 then some (NitrogenBalance.fitted intakeMg)
  else none

end NutriForm.Protein
