module

public import NutriForm.Reasoning
public import NutriForm.Transit
import Mathlib.Tactic.NormNum

@[expose] public section

namespace NutriForm.Glucose

/-- Quantify over all accepted schedules compatible with the supplied observation. -/
def Reachable (o : Observation) (a : Rat) : Prop :=
  ∃ (flows : List Transit.Flow) (s : Transit.State), Transit.run o.dose flows = some s ∧
    s.stomach = o.stomach ∧ s.absorbed = a ∧ s.other ≤ o.cap

theorem check_runs (o : Observation) (t : Rat) :
    (check o t).Means (Reachable o) t := by
  have heq : Feasible o = Reachable o :=
    funext fun a => propext (Transit.feasible_iff_exists_run o a)
  rw [← heq]
  exact check_correct o t

/-- With only the dose and stomach measurement, schedules exist on both sides. -/
theorem baseline_undetermined :
    (∃ x, Reachable baseline x ∧ x < target) ∧ (∃ y, Reachable baseline y ∧ target ≤ y) := by
  have h := check_runs baseline target
  rw [show check baseline target = .undetermined by decide +kernel] at h
  exact h

/-- The extra observation forces the threshold in every compatible trajectory.
The first conjunct prevents a vacuous claim about a physically impossible input. -/
theorem measured_entailed :
    (∃ a, Reachable measured a) ∧ ∀ a, Reachable measured a → target ≤ a := by
  have h := check_runs measured target
  rw [show check measured target = .entailed by decide +kernel] at h
  exact h

/-- How accurately must the other pool be bounded to force the 50 g conclusion? -/
theorem cap_threshold (c : Rat) (hc : 0 ≤ c) :
    (∀ a, Reachable { baseline with cap := c } a → target ≤ a) ↔ c ≤ 10 := by
  let o : Observation := { baseline with cap := c }
  have hv : o.valid := by norm_num [o, baseline, emptyingOnly, Observation.valid, hc]
  have hreach (a : Rat) : Feasible o a ↔ Reachable o a :=
    Transit.feasible_iff_exists_run o a
  change (∀ a, Reachable o a → target ≤ a) ↔ _
  have hlo : o.lower = max 0 (60 - c) := by
    norm_num [o, baseline, emptyingOnly, Observation.lower]
  constructor
  · intro h
    have hl := h o.lower ((hreach _).mp (endpoints o hv).1)
    rw [hlo, le_max_iff] at hl
    unfold target at hl
    rcases hl with hneg | hcap <;> linarith
  · intro h a ha
    have hl := ((feasible_iff o a).mp ((hreach a).mpr ha)).2.1
    rw [hlo, max_le_iff] at hl
    unfold target
    linarith

end NutriForm.Glucose
