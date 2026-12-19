module
public import NutriForm.Validation.Jackknife
public import NutriForm.Validation.Beverage

/-! Conditional meal contrasts and held-out participant predictions.
Keep timing, composition and glucose challenge endpoints separate. -/
@[expose] public section
namespace NutriForm.Validation.Meals

structure Result where
  suite : String
  study : String
  arm : String
  unit : String
  observed : Rat
  baseline : Rat
  predicted : Rat
  deriving Repr

def Result.errors (r : Result) : Rat × Rat :=
  ((r.baseline-r.observed).abs, (r.predicted-r.observed).abs)

def mae (rs : List Result) : Option (Rat × Rat) := do
  guard (!rs.isEmpty)
  return ((rs.map (·.errors.1)).sum / rs.length, (rs.map (·.errors.2)).sum / rs.length)

/-- Least squares through zero on matched differences. -/
def slope (points : List (Rat × Rat)) : Option Rat := do
  let den := (points.map fun (x,_) => x*x).sum
  guard (0 < den)
  return (points.map fun (x,y) => x*y).sum / den

namespace Order

structure Response where
  peak : Rat
  glucoseArea : Rat
  insulinArea : Rat
  deriving Repr, DecidableEq

/-- Shukla 2019, 15 with prediabetes. Glucose in mmol/L, insulin in pmol/L.
Use the protein + vegetables first sequence. Bread without orange juice. -/
def breadFirst : Response := ⟨288/100,1878/10,963821/10⟩
def breadLast : Response := ⟨156/100,1149/10,744285/10⟩

/-- Shukla 2017, 16 with type 2 diabetes. Bread and OJ as one course.
Glucose in mg/dL, insulin in µU/mL. Both studies use 180 minutes. -/
def juiceFirst : Response := ⟨75,67035/10,97697/10⟩
def juiceLast : Response := ⟨347/10,31247/10,73541/10⟩
def sandwich : Response := ⟨582/10,55871/10,88612/10⟩

/-- Relative reduction within each study. A value of 1 means that the
incremental response disappears. -/
def reduction (first last : Response) : Response :=
  ⟨1-last.peak/first.peak,1-last.glucoseArea/first.glucoseArea,1-last.insulinArea/first.insulinArea⟩

def fitted := reduction breadFirst breadLast

inductive Sequence where
  | first | together | last
  deriving Repr, DecidableEq

/-- Only the extreme sequences are in calibration. The midpoint is a
deliberate interpolation check against the excluded sandwich condition. -/
def predict (order : Sequence) (reference : Response) : Response :=
  let w : Rat := match order with | .first => 0 | .together => 1/2 | .last => 1
  ⟨reference.peak*(1-w*fitted.peak),reference.glucoseArea*(1-w*fitted.glucoseArea),
    reference.insulinArea*(1-w*fitted.insulinArea)⟩

def comparisons : List Result :=
  [(Sequence.last,"carbs last",juiceLast),(.together,"together",sandwich)].flatMap fun (o,id,y) =>
    let p := predict o juiceFirst
    let row := fun label => Result.mk ("order_" ++ label) "Shukla 2017" id
    [row "peak" "mg/dL" y.peak juiceFirst.peak p.peak,
     row "glucose" "mg_min/dL" y.glucoseArea juiceFirst.glucoseArea p.glucoseArea,
     row "insulin" "uU_min/mL" y.insulinArea juiceFirst.insulinArea p.insulinArea]

end Order

namespace Pairing

/-- Increment above baseline of the maximum of the seven arm means.
This differs from averaging the individual peak increments. -/
structure Curve where
  fasting : Rat
  m15 : Rat
  m30 : Rat
  m45 : Rat
  m60 : Rat
  m90 : Rat
  m120 : Rat
  deriving Repr

def Curve.peak (c : Curve) :=
  [c.m15,c.m30,c.m45,c.m60,c.m90,c.m120].foldl max c.fasting - c.fasting

def Curve.area (c : Curve) :=
  15/2 * (c.fasting + 2*(c.m15+c.m30+c.m45) + c.m60) +
  15 * (c.m60+2*c.m90+c.m120) - 120*c.fasting

structure Series where
  control : Curve
  doses : List (Rat × Curve)
  deriving Repr

/-- Meng et al., Table 2. Store tenths of mmol/L. Each addition has
its own 50 g available-carbohydrate white-bread reference group. -/
def starch : Series :=
  ⟨⟨51,52,59,72,77,71,68⟩,
    [(25/2,⟨50,52,63,76,83,76,72⟩),(25,⟨51,52,66,78,85,82,74⟩),(50,⟨50,53,69,83,89,83,77⟩)]⟩
def tuna : Series :=
  ⟨⟨52,52,64,75,78,72,65⟩,
    [(25/2,⟨53,53,67,77,79,69,63⟩),(25,⟨51,50,62,74,73,65,61⟩),(50,⟨50,51,63,74,73,59,57⟩)]⟩
def butter : Series :=
  ⟨⟨54,54,65,76,81,73,69⟩,
    [(56/10,⟨54,54,65,76,84,79,71⟩),(111/10,⟨53,55,66,74,77,73,69⟩),
     (222/10,⟨55,55,67,79,80,73,68⟩)]⟩

def Series.fit (s : Series) (read : Curve → Rat) : Option Rat :=
  slope (s.doses.map fun (dose,c) => (dose, (read c-read s.control)*180156/100000))

structure Additions where
  carb : Rat
  protein : Rat
  fat : Rat
  deriving Repr

def fit (read : Curve → Rat) : Option Additions := do
  return ⟨← starch.fit read, ← tuna.fit read, ← butter.fit read⟩

def predict (b meal : Additions) :=
  b.carb*meal.carb + b.protein*meal.protein + b.fat*meal.fat

/-- Giuntini et al., Tables 1 and 3. Capillary glucose in mg/dL.
Butter and cheese are additions to each variety's juice + bread control.
The cheese contains both fat and protein. -/
structure Meal where
  label : String
  nutrients : Additions
  control : Curve
  test : Curve
  deriving Repr

def moro : Curve := ⟨88,99,123,125,114,102,87⟩
def pera : Curve := ⟨92,98,128,127,113,100,93⟩
def extraButter : Additions := ⟨0,0,10⟩
def cheese : Additions := ⟨3/10,10,83/10⟩

def holdouts : List Meal :=
  [⟨"Moro + butter",extraButter,moro,⟨87,93,117,110,104,94,85⟩⟩,
   ⟨"Moro + cheese",cheese,moro,⟨89,95,126,120,104,96,90⟩⟩,
   ⟨"Pera + butter",extraButter,pera,⟨89,95,122,113,106,92,90⟩⟩,
   ⟨"Pera + cheese",cheese,pera,⟨88,92,115,115,102,88,84⟩⟩]

def comparisons (area : Bool) : Option (List Result) := do
  let read := if area then Curve.area else Curve.peak
  let b ← fit read
  return holdouts.map fun m =>
    ⟨if area then "pair_area" else "pair_peak","Giuntini 2025",m.label,
      if area then "mg_min/dL" else "mg/dL",read m.test-read m.control,
      b.carb*m.nutrients.carb,predict b m.nutrients⟩

end Pairing

namespace Individual
open GlucoseSamples Jackknife

/-- One measured 25 g challenge is the predictor. Only the lean cohort
can set the intercept, slope and baseline population forecast. -/
def training : List Beverage.Point :=
  leanCohort.map fun p => ⟨area p.medium,area p.high⟩

def fit := Beverage.fitLine training
def population := mean leanCohort Participant.high

def predict (b : Beverage.Line) (area25 : Rat) := b.intercept + b.slope*area25

/-- Internal check. Both the population mean and the response regression
are re-estimated without the participant under evaluation. -/
def leaveOneOut : Option (List Result) :=
  training.zipIdx.mapM fun (r,i) => do
    let rows := training.eraseIdx i
    let b ← Beverage.fitLine rows
    let avg := (rows.map (·.change)).sum / rows.length
    return ⟨"leave_one_out","Meyer-Gerspach",s!"participant {i+1}","mmol_min/L",
      r.change,avg,predict b r.dose⟩

def comparisons : Option (List Result) := do
  let b ← fit
  return obeseCohort.zipIdx.map fun (p,i) =>
    ⟨"individual","Meyer-Gerspach",s!"participant {i+13}","mmol_min/L",area p.high,
      population,predict b (area p.medium)⟩

end Individual

namespace Compensation

/-- Kuzma A, Table 2. The lower-calorie control contained 85 kcal/day.
Predict displaced solid-food kcal from incremental beverage kcal. -/
def training : List (Rat × Rat) :=
  [(515-85,2220-2180),(509-85,2220-2120)]
def fitted := slope training

/-- Reconstruct net energy from the separate food and beverage rows in
Davis Table 3. CHO excludes the test beverage. -/
def change (serving fat carb protein : Rat) :=
  4*(3*serving + carb + protein) + 9*fat

def davis : List (String × Rat × Rat) :=
  [("glucose",55,change 55 ((-119-58-48)/10) ((-187-104-183)/10) ((-91-96-42)/10)),
   ("fructose",555/10,change (555/10) ((-80-58-63)/10) ((-133-157-134)/10) ((-64-88-34)/10)),
   ("HFCS",541/10,change (541/10) ((-58-58-45)/10) ((-88-197-136)/10) ((-74-77-53)/10)),
   ("sucrose",532/10,change (532/10) ((-15-63-14)/10) ((213-180-70)/10) ((-42-94-20)/10))]

def buffet (fraction : Rat) : List Result :=
  davis.map fun (label,g,y) =>
    let kcal := 3*4*g
    ⟨"buffet","Davis",label,"kcal/day",y,kcal,kcal*(1-fraction)⟩

/-- A one-hour preload test. This is deliberately separate from repeated
daily compensation. The orange drink's sweetener is not coded as HFCS. -/
def lunch (fraction : Rat) : List Result :=
  [("orange juice",1056/10,11512/10),("orange drink",1191/10,12693/10)].map
    fun (label,kcal,food) =>
      ⟨"lunch","Orange preload 2024",label,"kcal",food+kcal-12399/10,kcal,kcal*(1-fraction)⟩

end Compensation
end NutriForm.Validation.Meals
