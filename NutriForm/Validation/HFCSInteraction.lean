module
public import NutriForm.Numbers

/-! Acute glucose response transfer across human beverage studies. All outcomes
are signed 0–60 minute incremental glucose AUC in mmol·min/L. -/
@[expose] public section
namespace NutriForm.Validation.HFCSInteraction

structure TrainingMeans where
  water : Rat
  glucose : Rat
  fructose : Rat
  freeMixture : Rat
  deriving Repr

/-- Yau et al. (2017), section 3.2, randomized crossover in seven healthy men.
Sugar doses are 36 g glucose equivalent, 36 g fructose, and 18 g of each.
The sucrose arm is outside this fit. -/
def yau : TrainingMeans := ⟨-748/100, 9673/100, 781/100, 6661/100⟩

def pureDose : Rat := 36
def mixedDose : Rat := pureDose / 2

structure Model where
  intercept : Rat
  glucoseSlope : Rat
  fructoseSlope : Rat
  interaction : Rat
  deriving Repr

def Model.predictAdditive (m : Model) (glucoseGrams fructoseGrams : Rat) : Rat :=
  m.intercept + m.glucoseSlope * glucoseGrams + m.fructoseSlope * fructoseGrams

def Model.predict (m : Model) (glucoseGrams fructoseGrams : Rat) : Rat :=
  m.predictAdditive glucoseGrams fructoseGrams + m.interaction * glucoseGrams * fructoseGrams

/-- Multiply the glucose and fructose shares by the total dose to make the
interaction linear in total dose at fixed composition. Its normalization
matches the bilinear fit at 36 g. At zero dose the mixture term is zero. -/
def Model.predictDoseLinear (m : Model) (glucoseGrams fructoseGrams : Rat) : Rat :=
  m.predictAdditive glucoseGrams fructoseGrams +
    m.interaction * pureDose * glucoseGrams * fructoseGrams / (glucoseGrams + fructoseGrams)

/-- Same single residual parameter, assigned to equal curvature in each
pure-sugar response. The mixed partial is zero. -/
def Model.predictSeparate (m : Model) (g f : Rat) : Rat :=
  m.predictAdditive g f + m.interaction / 2 * (g * (pureDose-g) + f * (pureDose-f))

def fitAdditive (y : TrainingMeans) : Model :=
  ⟨y.water, (y.glucose - y.water) / pureDose, (y.fructose - y.water) / pureDose, 0⟩

/-- Give each of the four observed arm means equal weight. The residual
direction on the water, glucose, fructose and mixture design is
(0, -1/2, -1/2, 1). Projecting onto it moves each pure arm up by one third of
the original mixed-arm residual. -/
def fitAdditiveLeastSquares (y : TrainingMeans) : Model :=
  let additive := fitAdditive y
  let adjustment := (y.freeMixture - additive.predict mixedDose mixedDose) / (3 * pureDose)
  {additive with
    glucoseSlope := additive.glucoseSlope + adjustment
    fructoseSlope := additive.fructoseSlope + adjustment}

/-- Keep the water and pure-arm estimates fixed. Estimate the cross-product
coefficient from the mixed arm residual. -/
def fitInteraction (y : TrainingMeans) : Model :=
  let additive := fitAdditive y
  {additive with
    interaction := (y.freeMixture - additive.predict mixedDose mixedDose) / (mixedDose * mixedDose)}

structure Sample where
  minute : Nat
  concentration : Rat
  deriving Repr

/-- Subtract the curve's own baseline and integrate signed increments over its
ordered sampling times. The result retains the input concentration units. -/
def incrementalArea (baseline : Sample) (samples : List Sample) : Rat :=
  let (_, area) := samples.foldl (fun (previous, area) next =>
    let minutes := (next.minute : Rat) - (previous.minute : Rat)
    let increment := (previous.concentration + next.concentration) / 2 - baseline.concentration
    (next, area + minutes * increment)) (baseline, 0)
  area

structure Holdout where
  label : String
  glucoseGrams : Rat
  fructoseGrams : Rat
  baseline : Sample
  samples : List Sample
  concentrationDivisor : Rat := 1
  deriving Repr

def Holdout.observed (h : Holdout) : Rat :=
  incrementalArea h.baseline h.samples / h.concentrationDivisor

def Holdout.predict (h : Holdout) (m : Model) : Rat :=
  m.predict h.glucoseGrams h.fructoseGrams

def Holdout.absoluteError (h : Holdout) (predicted : Rat) : Rat :=
  (predicted - h.observed).abs

def Holdout.error (h : Holdout) (m : Model) : Rat :=
  h.absoluteError (h.predict m)

/-- Patterson et al. (2018), Figure 1B, lean control cohort. Filled-circle
means read in mmol/L. The study reports about 40 g HFCS, with unassayed
composition. The default assumes 55% fructose and 45% glucose by mass. -/
def patterson (fructoseShare : Rat := 55/100) : Holdout :=
  { label := "Patterson 2018, lean adolescents"
    glucoseGrams := 40 * (1 - fructoseShare)
    fructoseGrams := 40 * fructoseShare
    baseline := ⟨0, 454/100⟩
    samples := [⟨15, 687/100⟩, ⟨30, 630/100⟩, ⟨45, 594/100⟩, ⟨60, 502/100⟩] }

/-- Le et al. (2012), Figure 2D and Table 1, HFCS arm. Filled blue circles
are reported least-squares means in mg/dL. Doses are the study's assayed
before/after means. -/
def le : Holdout :=
  { label := "Le 2012, healthy adults"
    glucoseGrams := 288/10
    fructoseGrams := 392/10
    baseline := ⟨0, 80⟩
    samples := [⟨15, 1075/10⟩, ⟨30, 1132/10⟩, ⟨60, 893/10⟩]
    concentrationDivisor := 180156/10000 }

def report (h : Holdout) : String :=
  let fmt := CLI.IR.fmt
  let interaction := fitInteraction yau
  let line := fun (modelName : String) (predicted : Rat) =>
    s!"  {modelName} {fmt predicted} (absolute error {fmt (h.absoluteError predicted)})."
  s!"{h.label} | {fmt h.glucoseGrams} g glucose + {fmt h.fructoseGrams} g fructose\n" ++
  s!"  Figure estimate {fmt h.observed}.\n" ++
  line "Additive (water and pure arms)" (h.predict (fitAdditive yau)) ++ "\n" ++
  line "Additive (four-arm least squares)" (h.predict (fitAdditiveLeastSquares yau)) ++ "\n" ++
  line "Bilinear interaction" (h.predict interaction) ++ "\n" ++
  line "Dose-linear interaction" (interaction.predictDoseLinear h.glucoseGrams h.fructoseGrams) ++ "\n" ++
  line "Separate curved responses" (interaction.predictSeparate h.glucoseGrams h.fructoseGrams)

def summary : String :=
  "Fructose × glucose and acute glycemia (0–60 min signed iAUC, mmol·min/L)\n" ++
  "Fit from Yau 2017 (water, pure sugars, and a free 1:1 mixture). " ++
  s!"Mixed arm {CLI.IR.fmt yau.freeMixture}, additive " ++
  s!"{CLI.IR.fmt ((fitAdditive yau).predict mixedDose mixedDose)}.\n" ++
  report (patterson (55/100)) ++ "\n" ++ report le ++ "\n" ++
  "Both interactions improve on both additive fits in lean adolescents and worsen the adult estimate.\n" ++
  "Separate curves also reproduce training and beat the four-arm additive fit in both studies.\n" ++
  "Cohorts, doses, and assays differ. These comparisons concern acute glycemia."

end NutriForm.Validation.HFCSInteraction
