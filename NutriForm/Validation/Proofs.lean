module
public import NutriForm.Validation.Holdout
public import NutriForm.Insulin.DynamicsProofs
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation

theorem studies_separate :
    ∀ x ∈ training, ∀ y ∈ evaluation, x.protocol.trial ≠ y.trial := by
  simp [training, evaluation, muffins]

theorem train_never_scored : ∀ x ∈ training, outcome x.protocol = none := by
  simp [training, outcome]

private theorem choose_best (a b : Candidate) :
    (choose a b).loss.squared ≤ a.loss.squared ∧
    (choose a b).loss.squared ≤ b.loss.squared := by
  unfold choose
  split
  · rename_i h; exact ⟨h.le, le_rfl⟩
  · rename_i h; exact ⟨le_rfl, le_of_not_gt h⟩

theorem winner_minimizes {xs : List Candidate} {c : Candidate} (h : winner xs = some c) :
    c ∈ xs ∧ ∀ x ∈ xs, c.loss.squared ≤ x.loss.squared := by
  cases xs with
  | nil => contradiction
  | cons a xs =>
    simp only [winner, Option.some.injEq] at h
    subst c
    induction xs generalizing a with
    | nil => simp
    | cons b rest ih =>
      rw [List.foldl_cons]
      obtain ⟨hm, low⟩ := ih (choose a b)
      have best := low _ (List.mem_cons_self ..)
      have ab := choose_best a b
      constructor
      · rcases List.mem_cons.mp hm with hm | hm
        · rw [hm]; unfold choose; split <;> simp
        · exact List.mem_cons_of_mem _ (List.mem_cons_of_mem _ hm)
      · intro x hx
        rcases List.mem_cons.mp hx with rfl | hx
        · exact best.trans ab.1
        rcases List.mem_cons.mp hx with rfl | hx
        · exact best.trans ab.2
        exact low x (List.mem_cons_of_mem _ hx)

/-- This assessment uses the same mass ledger as the original engine. -/
theorem intervention_net (x : Protocol) (c : Rat) :
    (x.input c).net = (1 - c) * (x.extraFat + x.extraCarb) / 4 := by
  unfold Protocol.input Insulin.Dynamics.Input.net Insulin.Dynamics.Input.fat
  dsimp only
  ring

end NutriForm.Validation

namespace NutriForm.Validation

theorem fold_exclusion (rs : List Observation) (id : Trial)
    (x y : Observation) (hx : x ∈ excluding id rs) (hy : y ∈ onlyStudy id rs) :
    x.protocol.trial ≠ y.protocol.trial := by
  simp [excluding] at hx
  simp [onlyStudy] at hy
  exact hy.2.symm ▸ hx.2

theorem all_test_rows (rs : List Observation) (x : Observation) (hx : x ∈ rs) :
    x ∈ onlyStudy x.protocol.trial rs := by simp [onlyStudy, hx]

end NutriForm.Validation
