module
public import NutriForm.Insulin.Integration
public import NutriForm.Insulin.Matrix

/-! Composition and preparation are separate. The orange comparisons hold
available carbohydrate and sugar proportions fixed to isolate physical form.
The pilot product's composition is only a proxy for the other preparations. -/
@[expose] public section
namespace NutriForm.Insulin.Integration

structure Product where
  id : String
  drink : Drinks.Drink
  processing : Matrix.Processing
  deriving Repr, DecidableEq

def glucose : Product := ⟨"glucose", .glucose, Matrix.glucoseDrink⟩
def fructose : Product := ⟨"fructose", .fructose, { Matrix.glucoseDrink with
  source := "Fructose solution, liquid timing assumption" }⟩
def sucrose : Product := ⟨"sucrose", .sucrose, Matrix.sucroseDrink⟩
def hfcs : Product := ⟨"hfcs55", .hfcs55, Matrix.hfcsDrink⟩
def orange : Product := ⟨"oj", .orange, Matrix.pilotOrangeJuice⟩
def products : List Product :=
  [glucose, fructose, hfcs, sucrose, orange,
   ⟨"whole", .orange, Matrix.wholeOrange⟩,
   ⟨"blended", .orange, Matrix.blendedOrange⟩,
   ⟨"pulp", .orange, Matrix.pulpOrangeJuice⟩,
   ⟨"pulp-free", .orange, Matrix.pulpFreeOrangeJuice⟩,
   ⟨"strained", .orange, Matrix.strainedOrangeJuice⟩,
   ⟨"pomace", .orange, Matrix.pomaceOrangeJuice⟩,
   ⟨"pasteurized", .orange, Matrix.industrialOrangeJuice⟩,
   ⟨"reconstituted", .orange, Matrix.reconstitutedOrangeJuice⟩,
   ⟨"hpp", .orange, Matrix.highPressureOrangeJuice⟩]

/-- End-of-block convention: four 30-minute bins precede the boundary.
All remaining substrate enters the next block. This is a timing approximation. -/
def Product.food (p : Product) (sensitivity : Matrix.Sensitivity := {}) : Food :=
  ⟨p.id, p.drink.fructoseShare,
   (Matrix.absorbWith sensitivity p.processing 1).bins.sum⟩

def protocol (p : Product) (grams : Rat) (servings addDays replaceDays : Nat) : List Day :=
  let dose : Day := {food := p.food {}, grams, servings}
  List.replicate addDays dose ++ List.replicate replaceDays {dose with mode := .replace}

end NutriForm.Insulin.Integration
