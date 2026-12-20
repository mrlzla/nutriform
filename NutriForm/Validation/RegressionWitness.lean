module
public import NutriForm.Validation.Regression

@[expose] public section
namespace NutriForm.Validation.Regression

/-- Propose an inverse by Gauss–Jordan elimination on the augmented matrix `[g | I]`.
A column with no nonzero pivot gives `none`. -/
def propose {n : Nat} (g : Mat n n) : Option (Mat n n) := do
  let mut rows := Array.ofFn fun i : Fin n =>
    (Array.ofFn fun j : Fin n => g i j) ++
      (Array.ofFn fun j : Fin n => if i = j then (1 : Rat) else 0)
  for column in [:n] do
    let mut pivot := n
    for candidate in [column:n] do
      if rows[candidate]![column]! != 0 then
        pivot := candidate
        break
    guard (pivot < n)
    rows := rows.swapIfInBounds column pivot
    let pivotRow := rows[column]!
    let divisor := pivotRow[column]!
    let normalized := pivotRow.map (· / divisor)
    rows := rows.set! column normalized
    for i in [:n] do
      if i != column then
        let row := rows[i]!
        let factor := row[column]!
        if factor != 0 then
          rows := rows.set! i (Array.ofFn fun j : Fin (n + n) =>
            row[j.val]! - factor * normalized[j.val]!)
  return fun i j => rows[i.val]![n + j.val]!

end NutriForm.Validation.Regression
