module
public import NutriForm.Food.Catalog
public import NutriForm.Food.Sunflower
public import NutriForm.Insulin.WholeDiet

/-! Composition-only constraints. Clinical readouts stay out of the objective.
Menu sizes refer to grams of edible food in the state described by the source. -/
@[expose] public section
namespace NutriForm.Food.Plans
open Insulin.WholeDiet

structure Recipe where
  name : String
  portions : List (String × Rat)
  deriving Repr

/-- A finite menu, deliberately including mixed and plant-only patterns.
Ingredients are illustrative. Portions are rescaled together to the target. -/
def recipes : List Recipe :=
  let base : List (String × Rat) :=
    [("us173904",70),("us169097",200),("us169967",200),("us170567",35),
     ("us171711",150),("us168462",100),("us171705",100)]
  let proteins : List (String × String × Rat) :=
    [("beef","us174033",180),("chicken","us171477",160),("salmon","us175168",190),
     ("tofu","us172475",230),("lentil","us172421",300)]
  let starches : List (String × String × Rat) :=
    [("rice","us169704",300),("potato","us170093",400),("beans","us173735",280)]
  let fats : List (String × String × Rat) :=
    [("olive","us171413",25),("butter","us173430",31),("sunflower",Sunflower.conventionalID,25),
     ("high-oleic",Sunflower.highOleicID,25)]
  let grid := proteins.flatMap fun (p,pid,pg) =>
    starches.flatMap fun (c,cid,cg) => fats.map fun (f,fid,fg) =>
      Recipe.mk (p ++ "-" ++ c ++ "-" ++ f) (base ++ [(pid,pg),(cid,cg),(fid,fg)])
  grid ++ [⟨"low-carb", [("us175168",250),("us173424",150),("us171705",250),
    ("us168462",150),("us170187",60),("us169967",200),("us171413",50)]⟩]

structure Plan where
  name : String
  portions : List (String × Rat)
  kcal : Rat
  diet : Diet
  fiber : Rat
  b12 : Option Rat
  calcium : Option Rat
  iron : Option Rat
  sodium : Option Rat
  partiallyHydrogenated : Bool
  deriving Repr

def Plan.sfaPct (p : Plan) := 900*p.diet.saturated/p.kcal

/-- Missing, trace and below-limit analytes never become silent zeros. -/
def sum (xs : List (Profile × Rat)) (key : String) (u : Measure) : Option Rat := do
  let values ← xs.mapM fun (p,g) => do
    guard (!p.volume && p.id.startsWith "us" && 0 < p.basis && 0 < g)
    return (← (p.read key u).numeric) * g / p.basis
  return values.sum

def build (catalog : List (String × Profile)) (target : Rat) (r : Recipe) : Option Plan := do
  let xs ← r.portions.mapM fun (id,g) => do return (← catalog.lookup id,g)
  let original ← sum xs "energy" .kcal
  guard (target > 0 && original > 0)
  let factor := target/original
  let scaled := fun key unit => (sum xs key unit).map (· * factor)
  let protein ← scaled "protein" .g
  let fat ← scaled "fat" .g
  let fiber ← scaled "fiber" .g
  let total ← scaled "total-carb" .g
  let s ← scaled "sfa" .g
  let m ← scaled "mufa" .g
  let p ← scaled "pufa" .g
  guard (total ≥ fiber && 0 ≤ s && 0 ≤ m && 0 ≤ p && s ≤ fat)
  let diet : Diet := ⟨⟨protein,fat,total-fiber⟩,s,m,p⟩
  return ⟨r.name,r.portions.map (fun (id,g) => (id,g*factor)),target,diet,fiber,
    scaled "b12" .mcg,scaled "calcium" .mg,scaled "iron" .mg,scaled "sodium" .mg,
    xs.any fun (p,_) => p.id == Sunflower.partiallyHydrogenatedID ||
      p.title.toLower.contains "partially hydrogenated"⟩

structure Limits where
  minProtein : Rat
  minFiber : Rat
  maxSatPct : Rat
  minB12 : Rat := 0
  deriving Repr

def Limits.valid (c : Limits) :=
  0 ≤ c.minProtein && 0 ≤ c.minFiber && 0 ≤ c.maxSatPct && c.maxSatPct ≤ 100 && 0 ≤ c.minB12

def feasible (c : Limits) (p : Plan) : Bool :=
  c.valid && p.diet.macros.protein ≥ c.minProtein && p.fiber ≥ c.minFiber &&
    p.sfaPct ≤ c.maxSatPct && (c.minB12 == 0 || p.b12.any (· ≥ c.minB12))

def dominates (a b : Plan) : Bool :=
  a.kcal == b.kcal && a.diet.macros.protein ≥ b.diet.macros.protein &&
  a.fiber ≥ b.fiber && a.sfaPct ≤ b.sfaPct &&
  (a.diet.macros.protein > b.diet.macros.protein || a.fiber > b.fiber || a.sfaPct < b.sfaPct)

def frontier (c : Limits) (xs : List Plan) : List Plan :=
  let allowed := xs.filter (feasible c)
  allowed.filter fun p => !(allowed.any (dominates · p))

/-- The measured daily diets can be compared on fatty acid substitution only
when total fat, carb and protein shares remain within 1.5 energy points. -/
def Plan.shares (p : Plan) : Insulin.Cholesterol.FatEnergy :=
  ⟨p.sfaPct,900*p.diet.mono/p.kcal,900*p.diet.poly/p.kcal⟩

def exchange (a b : Plan) (ldl : Rat) : Option Insulin.Cholesterol.Forecast := do
  guard (!a.partiallyHydrogenated && !b.partiallyHydrogenated)
  let x := a.diet.macros
  let y := b.diet.macros
  guard (a.kcal == b.kcal && 0 < a.kcal && [9*(x.fat-y.fat),4*(x.protein-y.protein),
    4*(x.carbohydrate-y.carbohydrate)].all (fun d => 100*d.abs ≤ 3/2*a.kcal))
  Insulin.Cholesterol.forecast ldl a.shares b.shares

def parseRecipe (line : String) : Option Recipe := do
  let name :: parts := (line.splitOn " ").filter (!·.isEmpty) | none
  guard (!parts.isEmpty && !name.contains ',' && !name.contains '"')
  let xs ← parts.mapM fun part => do
    let [id,value] := part.splitOn "=" | none
    let grams ← CLI.parseRat value
    guard (id.startsWith "us" && 0 < grams)
    return (id,grams)
  return ⟨name,xs⟩

/-- One table scan per menu. Reject the entire request on invalid rows. -/
def load (file : Option String) (target : Rat) : IO (List Plan) := do
  let mut rs := recipes
  if let some path := file then
    let mut custom := []
    let lines ← IO.FS.lines path
    for i in [:lines.size] do
      let line := lines[i]!.trimAscii.toString
      if line.isEmpty || line.startsWith "#" then continue
      let some recipe := parseRecipe line |
        throw (IO.userError s!"{path}:{i+1}: invalid menu row. Use a name followed by USDA food IDs as usID=GRAMS, with positive grams.")
      custom := recipe :: custom
    rs := custom.reverse
  let names := rs.map Recipe.name
  if names.isEmpty || names.eraseDups.length != names.length then
    throw (IO.userError "Expected at least one uniquely named recipe.")
  let ids := (rs.flatMap (fun r => r.portions.map Prod.fst)).eraseDups
  let mut cols : Array Fact := #[]
  let mut catalog := []
  let (path, lines) ← readTable "us.tsv"
  for i in [:lines.size] do
    let line := lines[i]!
    if line.startsWith "@\t" then
      let some col := parseColumn line |
        throw (IO.userError s!"{path}:{i+1}: invalid USDA nutrient column. Check its definition and unit.")
      cols := cols.push col
    else if ids.contains (line.takeWhile (· != '\t')).toString then
      let some p := parseRow "us.tsv" cols line |
        throw (IO.userError s!"{path}:{i+1}: invalid USDA record. Check the nutrient amounts and column count.")
      catalog := (p.id,p) :: catalog
  for id in ids do
    if (catalog.lookup id).isNone then throw (IO.userError s!"{path}: unknown USDA food {id}. Run nutriform food find TEXT us to look up IDs.")
  let mut plans := []
  for r in rs do
    let some p := build catalog target r | throw (IO.userError s!"Cannot build menu {r.name}. Use a positive calorie target and foods with compatible energy, macronutrient, fiber and fatty-acid measurements.")
    plans := p :: plans
  return plans.reverse

end NutriForm.Food.Plans
