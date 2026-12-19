module
public import Std
public import NutriForm.Validation.Flavanone
public import NutriForm.Validation.Interactions

/-! Exact-rational benchmark for signed peak-glucose contrasts from
sugar-matched orange beverages. This is separate from the absorption ledger. -/
@[expose] public section
namespace NutriForm.Validation.OrangeInteraction

inductive Cohort where
  | kerimi1 | kerimi2 | kerimi3 | garciaConesa
  deriving Repr, DecidableEq

structure PeakPair where
  cohort : Cohort
  label : String
  /-- Shared sugar dose in grams, using the nominal matched dose for García-Conesa. -/
  sugarGrams : Rat
  /-- Fraction of the product that is orange juice. The comparator has zero. -/
  juiceFraction : Rat
  /-- Total hesperidin per serving, in mg. The benchmark assumes zero
  for the formulated sugar control, whose assay is unavailable. -/
  hesperidinMg : Rat
  /-- Juice minus matched control, in mg/dL. -/
  observed : Rat
  deriving Repr

def mgDlPerMmolL : Rat := 180156/10000

/-- Sucrose, unlike glucose and fructose, uses the disaccharide molar mass.
The concentrations are in mmol/L and the serving is 200 mL. -/
def kerimiSugarGrams (glucose fructose sucrose : Rat) : Rat :=
  ((glucose + fructose) * (180156/1000) + sucrose * (3422965/10000)) / 5000

def fullSugar : Rat := kerimiSugarGrams 197 138 151
def halfSugar : Rat := kerimiSugarGrams 98 69 76

/-- Amount in 200 mL at 1 mmol/L. Kerimi gives approximate total
concentrations in Table 2, separately from the fortification amounts. -/
def hesperidinReferenceMg : Rat := Flavanone.mgPerMmol / 5

/-- Kerimi 2019, Table 2 and Fig. 10(a), approximately 6.90 vs 7.25 mmol/L. -/
def kerimi1 : PeakPair :=
  ⟨.kerimi1, "Kerimi 1", fullSugar, 1, hesperidinReferenceMg, (-35/100) * mgDlPerMmolL⟩

/-- Kerimi 2019, Table 2 and Fig. 10(a), approximately 7.10 vs 7.55 mmol/L. -/
def kerimi2 : PeakPair :=
  ⟨.kerimi2, "Kerimi 2", fullSugar, 1, hesperidinReferenceMg / 2, (-45/100) * mgDlPerMmolL⟩

/-- Kerimi 2019, Table 2 and Results, text-reported contrast of −0.5 mmol/L. -/
def kerimi3 : PeakPair :=
  ⟨.kerimi3, "Kerimi 3", halfSugar, 1/2, hesperidinReferenceMg / 2, Flavanone.peak⟩

def training : List PeakPair := [kerimi1, kerimi2, kerimi3]

/-- García-Conesa 2026, Tables 1, 2 and 4. Both contrasts use the same
0% juice sugar blend and come from one study. -/
def holdout : List PeakPair :=
  [⟨.garciaConesa, "50% juice", 25, 1/2, 6701/100, (1193 - 1216)/10⟩,
   ⟨.garciaConesa, "100% juice", 25, 1, 1224/10, (1138 - 1216)/10⟩]

def PeakPair.marker (row : PeakPair) : Rat := row.hesperidinMg / hesperidinReferenceMg

def PeakPair.centeredDose (row : PeakPair) : Rat := row.sugarGrams / fullSugar - 1

def PeakPair.product (row : PeakPair) : Rat := row.marker * row.centeredDose

def PeakPair.matrixProduct (row : PeakPair) : Rat := row.juiceFraction * row.centeredDose

structure Coefficients where
  matrix : Rat := 0
  marker : Rat := 0
  product : Rat := 0
  deriving Repr, DecidableEq

def predict (fit : Coefficients) (row : PeakPair) : Rat :=
  fit.matrix * row.juiceFraction + fit.marker * row.marker + fit.product * row.product

def noMatrix : Coefficients := {}

def trainingDot (x y : PeakPair → Rat) : Rat := (training.map fun r => x r * y r).sum

def matrixOnly : Coefficients :=
  { matrix := trainingDot PeakPair.juiceFraction PeakPair.observed /
      trainingDot PeakPair.juiceFraction PeakPair.juiceFraction }

def markerOnly : Coefficients :=
  { marker := trainingDot PeakPair.marker PeakPair.observed / trainingDot PeakPair.marker PeakPair.marker }

def matrixNormSq : Rat := trainingDot PeakPair.juiceFraction PeakPair.juiceFraction
def matrixMarkerDot : Rat := trainingDot PeakPair.juiceFraction PeakPair.marker
def markerNormSq : Rat := trainingDot PeakPair.marker PeakPair.marker

/-- Determinant of the Gram matrix for the two additive columns. -/
def additiveGramDet : Rat := matrixNormSq * markerNormSq - matrixMarkerDot^2

/-- Equal-weight least squares with the two surviving main-effect columns.
A common sugar main effect cancels in each matched contrast. -/
def additive : Coefficients :=
  let my := trainingDot PeakPair.juiceFraction PeakPair.observed
  let hy := trainingDot PeakPair.marker PeakPair.observed
  { matrix := (markerNormSq * my - matrixMarkerDot * hy) / additiveGramDet
    marker := (matrixNormSq * hy - matrixMarkerDot * my) / additiveGramDet }

/-- Determinant of the row design [matrix, marker, marker × centered sugar].
The two full-strength rows have zero in the third column. -/
def interactionDesignDet : Rat :=
  (kerimi1.juiceFraction * kerimi2.marker - kerimi2.juiceFraction * kerimi1.marker) *
    kerimi3.product

/-- The two full-strength rows determine the first two coefficients.
The diluted row then determines the product coefficient. -/
def interaction : Coefficients :=
  let marker := (kerimi1.observed - kerimi2.observed) / (kerimi1.marker - kerimi2.marker)
  let main : Coefficients :=
    { matrix := kerimi1.observed - marker * kerimi1.marker, marker := marker }
  { main with product := (kerimi3.observed - predict main kerimi3) / kerimi3.product }

/-- Unweighted mean absolute error across the specified contrasts in mg/dL. -/
def mae (rows : List PeakPair) (fit : Coefficients) : Rat :=
  (rows.map fun row => (predict fit row - row.observed).abs).sum / rows.length

def models : List (String × Coefficients) :=
  [("zero", noMatrix), ("matrix", matrixOnly), ("marker", markerOnly),
   ("additive", additive), ("interaction", interaction)]

/-- Independently perturb the two figure-read contrasts, in mmol/L.
The third was reported numerically. Refit both models on every perturbation. -/
def refit (delta1 delta2 : Rat) : Option (Coefficients × Coefficients) := do
  let ys := [kerimi1.observed + delta1 * mgDlPerMmolL,
    kerimi2.observed + delta2 * mgDlPerMmolL,kerimi3.observed]
  let xs := training.map fun r => [r.juiceFraction,r.marker]
  let zs := training.map fun r => [r.juiceFraction,r.marker,r.product]
  let some [a,b] := Interactions.leastSquares xs ys | none
  let some [c,d,e] := Interactions.leastSquares zs ys | none
  return (⟨a,b,0⟩,⟨c,d,e⟩)

def readingChecks : Option (List (Rat × Rat)) :=
  let shifts : List Rat := [-1/10,0,1/10]
  (shifts.flatMap fun x => shifts.map (x,·)).mapM fun (x,y) => do
    let (a,b) ← refit x y
    return (mae holdout a, mae holdout b)

def formatRat := Insulin.Matrix.reportNumber

def report (rows : List PeakPair) : String :=
  let predictions := rows.map fun row =>
    let values := String.intercalate " / " (models.map fun (_, fit) => formatRat (predict fit row))
    s!"{row.label} observed {formatRat row.observed}, predicted {values}"
  let errors := String.intercalate " / " (models.map fun (_, fit) => formatRat (mae rows fit))
  String.intercalate "\n" (predictions ++ [s!"MAE {errors}"])

def summary : String :=
  "Orange juice minus matched control Cmax (mg/dL)\n" ++
  s!"Predictions and MAE ordered as {String.intercalate " / " (models.map Prod.fst)}\n" ++
  "Training on three Kerimi cohorts (first two contrasts estimated from the figure)\n" ++
  report training ++ "\n" ++
  "García-Conesa holdout (two contrasts, one cohort)\n" ++ report holdout ++ "\n" ++
  "The additive and interaction designs have ranks 2 and 3. The interaction fits " ++
  "three coefficients to three training contrasts. The matrix and marker product " ++
  "columns coincide in training.\n" ++
  (match readingChecks with
  | none => "Figure sensitivity unavailable."
  | some rs => s!"Interaction MAE is lower for {(rs.filter fun (a,b) => b < a).length}/{rs.length} figure-reading scenarios (each estimated contrast shifted by −0.10, 0 or +0.10 mmol/L).")

end NutriForm.Validation.OrangeInteraction
