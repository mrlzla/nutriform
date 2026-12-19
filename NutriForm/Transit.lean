module

public import NutriForm.Model
import Mathlib.Tactic.Linarith

/-!
Discrete accounting for one oral glucose dose. The caller supplies the transfers
for each step as exact rational grams. Steps have no assigned duration or rates.
-/
namespace NutriForm.Transit

@[expose] public section

structure State where
  stomach : Rat
  /-- All unabsorbed dose outside the stomach, including any unabsorbed losses. -/
  other : Rat
  /-- Cumulative absorbed amount from this dose. -/
  absorbed : Rat
  deriving Repr, DecidableEq

def State.nonnegative (state : State) : Prop :=
  0 ≤ state.stomach ∧ 0 ≤ state.other ∧ 0 ≤ state.absorbed

def State.total (state : State) : Rat :=
  state.stomach + state.absorbed + state.other

structure Flow where
  emptying : Rat
  absorption : Rat
  deriving Repr

def initial (dose : Rat) : State :=
  { stomach := dose, other := 0, absorbed := 0 }

/-- Empty from the stomach, then absorb from the resulting outside amount. -/
def step (state : State) (flow : Flow) : Option State :=
  if 0 ≤ flow.emptying ∧ flow.emptying ≤ state.stomach ∧
      0 ≤ flow.absorption ∧ flow.absorption ≤ state.other + flow.emptying then
    some
      { stomach := state.stomach - flow.emptying
        other := state.other + flow.emptying - flow.absorption
        absorbed := state.absorbed + flow.absorption }
  else none

/-- Run a supplied schedule. A negative dose or any inadmissible step returns `none`. -/
def run (dose : Rat) (flows : List Flow) : Option State :=
  if 0 ≤ dose then flows.foldlM step (initial dose) else none

theorem step_invariants {state next : State} {flow : Flow}
    (hstate : state.nonnegative) (hstep : step state flow = some next) :
    next.nonnegative ∧ next.total = state.total := by
  unfold step at hstep
  split at hstep
  next hflow =>
    injection hstep with hnext
    subst next
    refine ⟨⟨sub_nonneg.mpr hflow.2.1, sub_nonneg.mpr hflow.2.2.2,
      add_nonneg hstate.2.2 hflow.2.2.1⟩, ?_⟩
    change (state.stomach - flow.emptying) + (state.absorbed + flow.absorption) +
      (state.other + flow.emptying - flow.absorption) = _
    unfold State.total
    linarith
  next =>
    contradiction

private theorem foldlM_step_invariants {state result : State} {flows : List Flow}
    (hstate : state.nonnegative) (hrun : flows.foldlM step state = some result) :
    result.nonnegative ∧ result.total = state.total := by
  induction flows generalizing state with
  | nil =>
    change some state = some result at hrun
    injection hrun with hresult
    subst result
    exact ⟨hstate, rfl⟩
  | cons flow rest ih =>
    cases hstep : step state flow with
    | none => simp [hstep] at hrun
    | some next =>
      have hnext := step_invariants hstate hstep
      have hrest : rest.foldlM step next = some result := by
        simpa [hstep] using hrun
      obtain ⟨hnonnegative, htotal⟩ := ih hnext.1 hrest
      exact ⟨hnonnegative, htotal.trans hnext.2⟩

/-- Every successful run leaves all three amounts nonnegative and accounts for the dose. -/
theorem run_invariants {dose : Rat} {flows : List Flow} {state : State}
    (hrun : run dose flows = some state) : state.nonnegative ∧ state.total = dose := by
  unfold run at hrun
  split at hrun
  next hdose =>
    have hstart : (initial dose).nonnegative := ⟨hdose, le_refl 0, le_refl 0⟩
    simpa [State.total, initial] using foldlM_step_invariants hstart hrun
  next =>
    contradiction

/-- Every prefix of an accepted schedule reaches a state that satisfies the invariants. -/
theorem run_prefix_invariants {dose : Rat} {first last : List Flow} {state : State}
    (hrun : run dose (first ++ last) = some state) :
    ∃ middle, run dose first = some middle ∧ middle.nonnegative ∧ middle.total = dose := by
  by_cases hdose : 0 ≤ dose
  · cases hprefix : first.foldlM step (initial dose) with
    | none => simp [run, hdose, hprefix] at hrun
    | some middle =>
      have hmiddle : run dose first = some middle := by simpa [run, hdose] using hprefix
      exact ⟨middle, hmiddle, run_invariants hmiddle⟩
  · simp [run, hdose] at hrun

/-- A successful run yields a feasible observation at any cap that bounds its other amount. -/
theorem feasible_of_run {dose cap : Rat} {flows : List Flow} {state : State}
    (hrun : run dose flows = some state) (hcap : state.other ≤ cap) :
    Feasible ⟨dose, state.stomach, cap⟩ state.absorbed := by
  obtain ⟨⟨hstomach, hother, habsorbed⟩, htotal⟩ := run_invariants hrun
  exact ⟨state.other, hstomach, habsorbed, hother, hcap, htotal.symm⟩

/-- Every feasible endpoint can also be reached in one step with freely supplied flows. -/
theorem feasible_iff_exists_run (o : Observation) (absorbed : Rat) :
    Feasible o absorbed ↔
      ∃ (flows : List Flow) (state : State), run o.dose flows = some state ∧
        state.stomach = o.stomach ∧ state.absorbed = absorbed ∧ state.other ≤ o.cap := by
  constructor
  · rintro ⟨other, hstomach, habsorbed, hother, hcap, htotal⟩
    refine ⟨[⟨o.dose - o.stomach, absorbed⟩], ⟨o.stomach, other, absorbed⟩, ?_, rfl, rfl, hcap⟩
    have hdose : 0 ≤ o.dose := by linarith
    have hemptying : 0 ≤ o.dose - o.stomach := by linarith
    have hstomach' : o.dose - o.stomach ≤ o.dose := by linarith
    have habsorption : absorbed ≤ o.dose - o.stomach := by linarith
    have hother' : o.dose - o.stomach - absorbed = other := by linarith
    simp [run, hdose, initial, step, hemptying, hstomach', habsorbed, habsorption, hother']
  · rintro ⟨flows, state, hrun, hstomach, habsorbed, hcap⟩
    have hfeasible := feasible_of_run hrun hcap
    cases o
    cases hstomach
    cases habsorbed
    exact hfeasible

example : run 75 [⟨35, 20⟩, ⟨25, 30⟩] = some ⟨15, 10, 50⟩ := by decide +kernel

example : run 75 [⟨35, 20⟩, ⟨25, 41⟩] = none := by decide +kernel

end
end NutriForm.Transit
