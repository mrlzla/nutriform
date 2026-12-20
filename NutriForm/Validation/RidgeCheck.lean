module
public import NutriForm.Validation.Ridge
public import NutriForm.Validation.RegressionCheck

@[expose] public section
namespace NutriForm.Validation.Regression

/-- Inputs are the normalized case weights actually used by the fitter.
    The first column must be an unpenalized intercept. -/
def ridgeInputs {m n : Nat} (x : Mat m n) (w : Vec m) (ridge : Rat) : Prop :=
  0 < m ∧ 0 < n ∧ 0 < ridge ∧ (∀ i, 0 < w i) ∧
  ∀ i (j : Fin n), j.val = 0 → x i j = 1

instance {m n : Nat} (x : Mat m n) (w : Vec m) (ridge : Rat) :
    Decidable (ridgeInputs x w ridge) := by unfold ridgeInputs; infer_instance

def verifyRidge (xs : Array (Array Float)) (y weights : Array Float)
    (ridge : Float) (b : Array Float) : Option (Certificate b.size) := do
  let p ← readProblem xs y b
  let q ← Sensitivity.binary64 ridge
  let ws := Vector.ofFn fun i : Fin xs.size => (entry weights i.val).getD 0
  let w := view ws
  guard (represents weights w)
  guard (ridgeInputs p.design w q)
  certifySystem (ridgeGram p.design w q) (ridgeRhs p.design p.response w) p.candidate

end NutriForm.Validation.Regression
