module
public import NutriForm.Food.Plans

public section
namespace NutriForm.Food.Plans

theorem frontier_spec (c : Limits) (xs : List Plan) (p : Plan) :
    p ∈ frontier c xs ↔ p ∈ xs ∧ feasible c p ∧
       ∀ q ∈ xs, feasible c q → dominates q p = false := by
  simp [frontier,List.mem_filter,List.any_eq_false]
  intro _
  exact and_comm

theorem no_self_dominance (p : Plan) : dominates p p = false := by
  simp [dominates]

theorem unknown_b12_fails {p : Plan} {c : Limits} (hn : p.b12 = none)
    (h : c.minB12 ≠ 0) : feasible c p = false := by
  simp [feasible,hn,h]

end NutriForm.Food.Plans
