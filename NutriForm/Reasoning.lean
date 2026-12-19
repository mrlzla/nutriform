module
public import NutriForm.Checker
public import NutriForm.Bounds

@[expose] public section

namespace NutriForm

/-- A semantic specification that mentions only possible worlds and the query.
Entailment and refutation both require a nonempty model. -/
def Verdict.Means (v : Verdict) (possible : Rat → Prop) (t : Rat) : Prop :=
  match v with
  | .inconsistent => ¬ ∃ x, possible x
  | .entailed => (∃ x, possible x) ∧ ∀ x, possible x → t ≤ x
  | .refuted => (∃ x, possible x) ∧ ∀ x, possible x → x < t
  | .undetermined => (∃ x, possible x ∧ x < t) ∧ (∃ y, possible y ∧ t ≤ y)

/-- Every value in the interval must be attainable, including both endpoints. -/
def ExactBounds (possible : Rat → Prop) (bounds : Option Interval) : Prop :=
  ∀ x, possible x ↔ match bounds with
    | none => False
    | some i => i.lower ≤ x ∧ x ≤ i.upper

theorem classify_correct {p : Rat → Prop} {b : Option Interval}
    (h : ExactBounds p b) (t : Rat) : (classify b t).Means p t := by
  cases b with
  | none =>
    exact fun ⟨x, hx⟩ => (h x).mp hx
  | some i =>
    change ∀ x, p x ↔ i.lower ≤ x ∧ x ≤ i.upper at h
    simp only [classify]
    split
    · rename_i hbad
      rintro ⟨x, hx⟩
      obtain ⟨hl, hu⟩ := (h x).mp hx
      exact hbad.not_ge (hl.trans hu)
    · rename_i hgood
      have hle := le_of_not_gt hgood
      have lo := (h i.lower).mpr ⟨le_rfl, hle⟩
      have hi := (h i.upper).mpr ⟨hle, le_rfl⟩
      split
      · rename_i ht
        exact ⟨⟨_, lo⟩, fun x hx => ht.trans ((h x).mp hx).1⟩
      · rename_i ht
        split
        · rename_i hu
          exact ⟨⟨_, hi⟩, fun x hx => lt_of_le_of_lt ((h x).mp hx).2 hu⟩
        · rename_i hu
          exact ⟨⟨_, lo, lt_of_not_ge ht⟩, ⟨_, hi, le_of_not_gt hu⟩⟩

theorem observation_exact (o : Observation) : ExactBounds (Feasible o) o.bounds := by
  intro x
  by_cases hv : o.valid <;> simp [feasible_iff, Observation.bounds, hv]

/-- End-to-end correctness for any rational dose, stomach, cap and threshold.
No validity premise is needed, even for inconsistent observations. -/
theorem check_correct (o : Observation) (t : Rat) :
    (check o t).Means (Feasible o) t :=
  classify_correct (observation_exact o) t

end NutriForm
