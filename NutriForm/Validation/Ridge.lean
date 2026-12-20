module
public import NutriForm.Validation.Regression

@[expose] public section
namespace NutriForm.Validation.Regression

def penalty {n : Nat} (ridge : Rat) (j : Fin n) : Rat :=
  if j.val = 0 then 0 else ridge

def ridgeGram {m n : Nat} (x : Mat m n) (w : Vec m) (ridge : Rat) : Mat n n :=
  fun i j => dot (fun k => w k * x k i) (fun k => x k j) +
    (if i = j then penalty ridge i else 0)

def ridgeRhs {m n : Nat} (x : Mat m n) (y w : Vec m) : Vec n :=
  fun i => dot (fun k => w k * x k i) y

def ridgeNormal {m n : Nat} (x : Mat m n) (y w : Vec m) (ridge : Rat) (b : Vec n) : Prop :=
  ∀ i, dot (ridgeGram x w ridge i) b = ridgeRhs x y w i

instance {m n : Nat} (x : Mat m n) (y w : Vec m) (ridge : Rat) (b : Vec n) :
    Decidable (ridgeNormal x y w ridge b) := by unfold ridgeNormal; infer_instance

end NutriForm.Validation.Regression
