module
public import Std

/-! Exact OLS certificate predicates. No floating-point linear algebra is
    trusted by the checker. The rows are the numbers after preprocessing. -/
@[expose] public section
namespace NutriForm.Validation.Regression

abbrev Vec (n : Nat) := Fin n → Rat
abbrev Mat (m n : Nat) := Fin m → Vec n

def dot {n : Nat} (a b : Vec n) : Rat :=
  ((List.finRange n).map fun i => a i * b i).sum

def gram {m n : Nat} (x : Mat m n) : Mat n n :=
  fun i j => dot (fun k => x k i) (fun k => x k j)

def rhs {m n : Nat} (x : Mat m n) (y : Vec m) : Vec n :=
  fun i => dot (fun k => x k i) y

def normal {m n : Nat} (x : Mat m n) (y : Vec m) (b : Vec n) : Prop :=
  ∀ i, dot (gram x i) b = rhs x y i

def inverse {n : Nat} (g w : Mat n n) : Prop :=
  ∀ i j, dot (w i) (fun k => g k j) = if i = j then 1 else 0

instance {m n : Nat} (x : Mat m n) (y : Vec m) (b : Vec n) :
    Decidable (normal x y b) := by unfold normal; infer_instance

instance {n : Nat} (g w : Mat n n) : Decidable (inverse g w) := by
  unfold inverse
  infer_instance

end NutriForm.Validation.Regression
