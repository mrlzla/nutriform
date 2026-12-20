module
public import NutriForm.Validation.AdaptiveBands
public import NutriForm.Validation.MediationTransport

/-! Contracts for the actual forecasting and holdout functions. Study and
    person keys are supplied by the preparer. Identity across study aliases
    and the accuracy of measurements are outside these contracts. -/
public section
namespace NutriForm.Validation

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

namespace PersonalGlucose

theorem forecast_ready {b rule s r p} (h : forecast b rule s r = some p) :
    s.available ≤ r.minute ∧ r.valid = true ∧ p.input = r ∧
    p.estimate.isFinite = true ∧ p.population.isFinite = true := by
  simp only [forecast, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,hg,prev,hp,_,hf,rfl⟩ := h
  simp only [project, bind, Option.bind_eq_some_iff] at hp
  obtain ⟨_,ht,_⟩ := hp
  have ready := guard_ok ht
  simp only [Bool.and_eq_true, decide_eq_true_eq] at ready
  exact ⟨ready.1.1,(Bool.and_eq_true _ _ ▸ guard_ok hg).1,rfl,
    Bool.and_eq_true _ _ ▸ guard_ok hf⟩

theorem observed_window {p y updated} (h : observe p y = some updated) :
    updated.available = p.input.minute + 120 ∧ updated.count = p.before.count + 1 ∧
    updated.adjustment.all Float.isFinite = true ∧ updated.covariance.all Float.isFinite = true := by
  simp only [observe, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,_,_,_,_,hf,rfl⟩ := h
  exact ⟨rfl,rfl,Bool.and_eq_true _ _ ▸ guard_ok hf⟩

/-- A state that consumed this meal cannot be used to predict another
    meal before the first two-hour response window has closed. -/
theorem no_overlap {b rule s r p y updated b' rule' next q}
    (first : forecast b rule s r = some p) (learn : observe p y = some updated)
    (later : forecast b' rule' updated next = some q) :
    r.minute + 120 ≤ next.minute := by
  have ready := (forecast_ready later).1
  rwa [(observed_window learn).1,(forecast_ready first).2.2.1] at ready

end PersonalGlucose

namespace AdaptiveBands
open PersonalTransfer (Panel)

/-- Both source partitions omit the test study. No (study, person) key
    can occur in both partitions, even with multiple recording sessions. -/
theorem splitExcluding_safe {data study} {train cal : Panel}
    (h : splitExcluding data study = some (train,cal)) :
    (∀ x ∈ train, x ∈ data ∧ x.study ≠ study) ∧
    (∀ y ∈ cal, y ∈ data ∧ y.study ≠ study) ∧
    ∀ x ∈ train, ∀ y ∈ cal, (x.study,x.person) ≠ (y.study,y.person) := by
  simp only [splitExcluding, split, bind, Option.bind_eq_some_iff, pure,
    Option.some.injEq, Prod.mk.injEq] at h
  obtain ⟨selected,_,rfl,rfl⟩ := h
  simp only [Array.mem_filter,bne_iff_ne,Bool.not_eq_true']
  refine ⟨fun _ h => h.1,fun _ h => h.1,?_⟩
  intro x hx y hy eq
  have excl := hx.2
  rw [eq,hy.2] at excl
  contradiction

end AdaptiveBands

namespace MediationTransport

/-- Even a caller passing source groups directly to calibrate must exclude
    the target study and match both marker and endpoint. -/
theorem calibration_safe {sources key early p}
    (h : calibrate sources key early = some p) :
    ∀ g ∈ sources, key.study ≠ g.key.study ∧ key.marker = g.key.marker ∧
      key.endpoint = g.key.endpoint := by
  simp only [calibrate, bind, Option.bind_eq_some_iff] at h
  obtain ⟨_,hg,_⟩ := h
  have valid := guard_ok hg
  simp only [Bool.and_eq_true] at valid
  intro g hmem
  obtain ⟨i,hi,rfl⟩ := Array.mem_iff_getElem.mp hmem
  have matchKey := Array.all_eq_true.mp valid.1.2 i hi
  simp only [compatible,Bool.and_eq_true, bne_iff_ne,beq_iff_eq] at matchKey
  exact ⟨matchKey.1.1.2,matchKey.1.2,matchKey.2⟩

end MediationTransport

namespace SequentialMediation

theorem Fit.no_intermediate {f : Fit} {x active v}
    (h : f.forecast x active none = some v) :
    v = dot (design x active) f.reduced ∧ v.isFinite = true := by
  simp only [Fit.forecast, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨_,_,_,hf,rfl⟩ := h
  exact ⟨rfl, guard_ok hf⟩

end SequentialMediation
end NutriForm.Validation
