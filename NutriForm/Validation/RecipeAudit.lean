module
public import NutriForm.Validation.Interactions
public import NutriForm.Food.Catalog

/-! Audit the three García-Conesa recipes with approximately matched sugars.
No response values are read. Check the design before fitting any outcome. -/
@[expose] public section
namespace NutriForm.Validation.RecipeAudit
open Food Interactions

def recipeIDs := ["lab0","lab50","lab100"]

def recipes : IO (Option (List Profile)) := do
  let rows ← recipeIDs.mapM assay
  return rows.mapM id

structure Pair where
  left : String
  right : String
  complete : Nat
  jointFit : Bool
  deriving Repr

/-- Each column keeps its own analytical unit. The intercept accounts for
the common response. Unknown values never enter a product as zero. -/
def assess (profiles : List Profile) (a b : Fact) : Pair :=
  let inputs := profiles.filterMap fun p => do
    let x ← (p.read a.key a.unit).numeric
    let y ← (p.read b.key b.unit).numeric
    return (⟨x,y⟩ : Exposure)
  let xs := inputs.map (features .product)
  ⟨a.key,b.key,xs.length, (leastSquares xs (List.replicate xs.length 0)).isSome⟩

def pairs (profiles : List Profile) : List Pair :=
  let facts := profiles.head?.map (·.facts) |>.getD []
  facts.zipIdx.flatMap fun (a,i) => (facts.drop (i+1)).map (assess profiles a)

def Pair.matches (pair : Pair) (a b : String) : Bool :=
  (pair.left == a && pair.right == b) || (pair.left == b && pair.right == a)

def summary (profiles : List Profile) : String :=
  let ps := pairs profiles
  let complete := ps.filter (·.complete == profiles.length)
  let selected := [("fiber","hesperidin"),("c","totalpoly"),("potassium","hesperidin"),
    ("glucose","fructose"),("calcium","magnesium")]
  let coverage := selected.map fun (a,b) =>
    let n := (ps.find? (·.matches a b)).map (·.complete)
    s!"  {a} × {b}  {n.elim "unavailable" toString}/{profiles.length} recipes quantified"
  String.intercalate "\n" ([
    "García-Conesa recipe audit, 0%, 50%, 100% juice at nominally matched sugars",
    s!"{ps.length} pairs, {complete.length} fully quantified, {(ps.filter (·.jointFit)).length} support a joint fit.",
    "Estimating an intercept, two main effects and a product requires at least four independent design rows."
    ] ++ coverage ++ ["Missing and below-limit entries remain unknown. No coefficients assigned."])

end NutriForm.Validation.RecipeAudit
