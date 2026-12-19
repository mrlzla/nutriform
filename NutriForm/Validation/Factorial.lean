module
public import NutriForm.Insulin.Matrix

/-! Calibration and external transfer for a randomized GI × fiber meal factorial. -/
@[expose] public section
namespace NutriForm.Validation.Factorial

/-- All four arms of one cohort, indexed by high GI and high fiber. -/
structure Cells where
  lowLow : Rat
  highLow : Rat
  lowHigh : Rat
  highHigh : Rat
  deriving Repr, DecidableEq

structure Effects where
  reference : Rat
  gi : Rat
  fiber : Rat
  interaction : Rat
  deriving Repr, DecidableEq

def Effects.predict (b : Effects) (highGI highFiber : Bool) : Rat :=
  b.reference + (if highGI then b.gi else 0) + (if highFiber then b.fiber else 0) +
    (if highGI && highFiber then b.interaction else 0)

def Cells.fit (y : Cells) : Effects :=
  ⟨y.lowLow, y.highLow - y.lowLow, y.lowHigh - y.lowLow,
    y.highHigh - y.highLow - y.lowHigh + y.lowLow⟩

/-- Percentage-point effects relative to each study's own low-GI, low-fiber arm.
Used only with a nonzero reference. -/
def Cells.percentChange (y : Cells) : Cells :=
  let pct := fun arm => 100 * (arm - y.lowLow) / y.lowLow
  ⟨0, pct y.highLow, pct y.lowHigh, pct y.highHigh⟩

/-- Equal-weight least squares over the three non-reference arm contrasts,
with the intercept fixed to the normalized reference (zero). -/
def Cells.fitAdditive (y : Cells) : Effects :=
  ⟨y.lowLow, y.highLow - y.lowLow + y.fit.interaction / 3,
    y.lowHigh - y.lowLow + y.fit.interaction / 3, 0⟩

def Cells.mae (y : Cells) (b : Effects) : Rat :=
  let error := fun p o : Rat => max (p - o) (o - p)
  (error (b.predict true false) y.highLow + error (b.predict false true) y.lowHigh +
    error (b.predict true true) y.highHigh) / 3

structure Trial where
  name : String
  participants : Nat
  minutes : Nat
  glycemicIndex : Cells
  fiberGrams : Cells
  glucoseAUC : Cells
  insulinAUC : Cells
  deriving Repr, DecidableEq

/-- Gaesser et al. (2019), Tables 1, 3 and 5. Glucose in mg/dL × h,
insulin in μU/mL × h. All 11 healthy adults took all four breakfasts. -/
def training : Trial :=
  ⟨"Gaesser 2019", 11, 240, ⟨43, 70, 44, 71⟩, ⟨43/10, 36/10, 204/10, 203/10⟩,
    ⟨383, 419, 380, 420⟩, ⟨106, 130, 76, 135⟩⟩

/-- Silva et al. (2015), Table 1, Results and Figure 2. Values use the
article's reported AUC scale. A distinct Brazilian type 2 diabetes cohort. -/
def holdout : Trial :=
  ⟨"Silva 2015", 14, 180, ⟨398/10, 609/10, 377/10, 604/10⟩, ⟨2, 25/10, 62/10, 6⟩,
    ⟨894/100, 962/100, 895/100, 924/100⟩, ⟨6154/100, 6572/100, 5416/100, 5724/100⟩⟩

def nullModel : Effects := ⟨0, 0, 0, 0⟩

def scores (calibration test : Cells) : List Rat :=
  let observed := test.percentChange
  let fitted := calibration.percentChange
  [observed.mae nullModel, observed.mae fitted.fitAdditive, observed.mae fitted.fit]

def format (values : List Rat) : String :=
  String.intercalate " / " (values.map NutriForm.Insulin.Matrix.reportNumber)

def endpointSummary (label : String) (calibration test : Cells) : String :=
  let fitted := calibration.percentChange
  let observed := test.percentChange
  s!"  {label} interaction, calibration / excluded {format [fitted.fit.interaction,
    observed.fit.interaction]} pp. External MAE, zero / additive / factorial " ++
    s!"{format (scores calibration test)} pp"

def summary : String :=
  "Randomized breakfast GI × fiber factorial, relative to each study’s low-GI low-fiber arm\n" ++
    "Calibrate on Gaesser 2019 (11 healthy adults, 4 h). " ++
    "Test on Silva 2015 (14 adults with type 2 diabetes, 3 h).\n" ++
    endpointSummary "Glucose AUC" training.glucoseAUC holdout.glucoseAUC ++ "\n" ++
    endpointSummary "Insulin AUC" training.insulinAUC holdout.insulinAUC ++ "\n" ++
    "The fitted interactions reverse sign in the excluded study. " ++
    "The estimates apply to the assigned breakfast recipes."

end NutriForm.Validation.Factorial
