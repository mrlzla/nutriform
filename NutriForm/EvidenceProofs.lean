module

public import NutriForm.Library
public import NutriForm.Reasoning
import Mathlib.Tactic.Linarith

@[expose] public section
namespace NutriForm.Evidence

/-- Only the sensitivity query imposes a hypothetical total error budget.
For a ratio its underlying value must also be nonnegative. -/
def Compatible (r : Record) (q : Claim) (x : Rat) : Prop :=
  match q.target with
  | .displayed | .randomizedReport => x = r.estimate.value
  | .confidenceRange => ∃ i, r.ci95 = some i ∧ i.lower ≤ x ∧ x ≤ i.upper
  | .sensitivity e =>
    |x - r.estimate.value| ≤ e ∧ (r.scope.scale.isRatio = true → 0 ≤ x)

theorem mem_matching (rs : List Record) (q : Claim) (r : Record) :
    r ∈ matching rs q ↔ r ∈ rs ∧ r.scope = q.scope := by simp [matching]

theorem scope_gate (r : Record) (q : Claim) (mismatch : r.scope ≠ q.scope)
    (valid : r.valid = true) : assessRange r q = .error .scopeMismatch := by
  simp [assessRange, valid, mismatch]

theorem cohort_gate (r : Record) (t : Rat) (h : r.source.design = .cohort)
    (valid : r.valid = true) :
    assessRange r ⟨r.scope, .randomizedReport, t⟩ = .error .observational := by
  simp [assessRange, valid, h]

theorem range_exact {r : Record} {q : Claim} {i : Interval}
    (h : assessRange r q = .ok i) : ExactBounds (Compatible r q) (some i) := by
  intro x
  change Compatible r q x ↔ i.lower ≤ x ∧ x ≤ i.upper
  by_cases hv : r.valid = true
  · by_cases hs : r.scope = q.scope
    · cases ht : q.target with
      | displayed =>
        simp [assessRange, hv, hs, ht] at h
        subst i
        simp [Compatible, ht, le_antisymm_iff, and_comm]
      | randomizedReport =>
        by_cases hc : r.source.design = .cohort
        · simp [assessRange, hv, hs, ht, hc] at h
        · simp [assessRange, hv, hs, ht, hc] at h
          subst i
          simp [Compatible, ht, le_antisymm_iff, and_comm]
      | confidenceRange =>
        cases hi : r.ci95 with
        | none => simp [assessRange, hv, hs, ht, hi] at h
        | some b =>
          simp [assessRange, hv, hs, ht, hi] at h
          subst i
          simp [Compatible, ht, hi]
      | sensitivity e =>
        by_cases he : e < 0
        · simp [assessRange, hv, hs, ht, he] at h
        · simp [assessRange, hv, hs, ht, he] at h
          subst i
          cases hr : r.scope.scale.isRatio <;>
            simp [Compatible, ht, ← hs, hr, abs_le, add_comm, and_left_comm, and_comm]
    · simp [assessRange, hv, hs] at h
  · simp [assessRange, hv] at h

/-- For every successful query, prove the verdict against the independent proposition. -/
theorem assess_correct {r : Record} {q : Claim} {v : Verdict}
    (h : assess r q = .ok v) : v.Means (Compatible r q) q.threshold := by
  cases hi : assessRange r q with
  | error gap => simp [assess, hi, Except.map] at h
  | ok i =>
    have hv : classify (some i) q.threshold = v := by simpa [assess, hi, Except.map] using h
    rw [← hv]
    exact classify_correct (range_exact hi) _

theorem position_below (i : Interval) (t : Rat) :
    position i t = .below ↔ i.upper < t := by
  unfold position
  split_ifs <;> simp_all

theorem position_above (i : Interval) (t : Rat) (h : i.lower ≤ i.upper) :
    position i t = .above ↔ t < i.lower := by
  unfold position
  split_ifs <;> simp_all
  linarith

theorem position_overlaps (i : Interval) (t : Rat) :
    position i t = .overlaps ↔ i.lower ≤ t ∧ t ≤ i.upper := by
  unfold position
  split_ifs <;> simp_all

end NutriForm.Evidence
