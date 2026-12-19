module
public import NutriForm.Insulin.Regulation
public import NutriForm.Validation.Meals
public import NutriForm.Validation.Excursions

@[expose] public section
namespace NutriForm.Validation.Feedback
open Insulin.Regulation

/-- Yau §3.3. These two arms share participants with the calibration arms. -/
def mixed : Hormones := ⟨-1316/10,12528/10,-28985/10⟩
def sucrose : Hormones := ⟨4993/10,11723/10,-35461/10⟩

def hormoneTests : List Meals.Result :=
  [("free mixture",mixed,392708/10),("sucrose",sucrose,370521/10)].flatMap fun (label,y,ins) =>
    let h := signals 18 18
    let row := fun name => Meals.Result.mk name "Yau" label "pg_min/mL"
    [row "GLP-1" y.glp water.glp h.glp,row "GIP" y.gip water.gip h.gip,
     row "ghrelin" y.ghrelin water.ghrelin h.ghrelin,
     row "insulin from GIP" ins ((593425/10+65106/10)/2) (insulinFromGIP h)]

structure Challenge where
  study : String
  label : String
  mix : Mix
  kcal : Rat
  minutes : Rat
  control : Rat
  observed : Rat
  prior : Rat := 0
  elapsed : Rat := 0
  deriving Repr

/-- Robayo 2024 Table 2. Juice uses a representative split, and the orange
drink is a 50:50 sensitivity assumption. Monsivais 2007 Tables 1 and 3,
10:10 to 12:30 from serving time. Lausanne trial §2.2, §2.3 and buffet table. -/
def challenges : List Challenge :=
  [⟨"Robayo","OJ",⟨1/2,1/2⟩,1056/10,60,12399/10,11512/10,0,0⟩,
   ⟨"Robayo","orange drink",⟨1/2,1/2⟩,1191/10,60,12399/10,12693/10,0,0⟩,
   ⟨"Monsivais","HFCS 42",⟨58/100,42/100⟩,214,140,1008,979,0,0⟩,
   ⟨"Monsivais","HFCS 55",⟨45/100,55/100⟩,213,140,1008,969,0,0⟩,
   ⟨"Monsivais","sucrose",⟨1/2,1/2⟩,213,140,1008,957,0,0⟩,
   ⟨"Lausanne","two drinks",⟨1/2,1/2⟩,85,20,942,791,149,230⟩]

/-- Side-by-side controls: no displacement, earlier daily fraction and
time-independent mean of the same two short-interval calibration points. -/
def tests (p : Path) (memory := true) : Option (List Meals.Result) := do
  let k ← calibrate p
  return challenges.map fun h =>
    let a : Appetite := ⟨if memory then h.prior else 0⟩
    let e := eat p k h.mix h.kcal h.minutes h.elapsed a
    ⟨p.name,h.study,h.label,"kcal",h.observed,h.control,h.control-e.displaced⟩

def fixed (name : String) (fraction : Rat) : List Meals.Result :=
  challenges.map fun h =>
    ⟨name,h.study,h.label,"kcal",h.observed,h.control,h.control-fraction*(h.kcal+h.prior)⟩

def mealTests : Option (List (String × List Meals.Result)) := do
  let daily ← Meals.Compensation.fitted
  let models ← paths.mapM fun p => do return (p.name,← tests p)
  return [("none",fixed "none" 0),("daily",fixed "daily" daily),
    ("constant",fixed "constant" ((60/100+45/100)/2))] ++ models

/-- Hinshaw 2013 reports breakfast/lunch/dinner estimated profiles
11.2/7.9/8.1 and 5.1/7.6/7.2. Only breakfast supplies the scale. -/
def clockTests : List Meals.Result :=
  [("healthy",112/10,79/10,81/10),("type 1 diabetes",51/10,76/10,72/10)].flatMap
    fun (label,b,l,d) =>
      let mk := fun name y phase =>
        Meals.Result.mk label "Hinshaw" name "SI" y b (b*sensitivity {} phase)
      [mk "lunch" l .lunch,mk "dinner" d .dinner]

end NutriForm.Validation.Feedback
