module
public import Mathlib.Algebra.BigOperators.Ring.Finset
public import Mathlib.Algebra.Order.BigOperators.Group.Finset
public import Mathlib.Algebra.Order.Field.Rat
public import Mathlib.Data.Fintype.BigOperators
public import Mathlib.Tactic.NormNum

@[expose] public section

open scoped BigOperators

/-! Finite potential-outcome models for a binary exposure and outcome. -/

namespace NutriForm.Causality

/-- Potential outcomes under the reference exposure and the alternative exposure,
respectively. The outcome `true` denotes the event whose risk is measured. -/
abbrev PotentialOutcomes := Bool × Bool

def PotentialOutcomes.outcome (potential : PotentialOutcomes) (exposure : Bool) : Bool :=
  if exposure then potential.2 else potential.1

/-- A finite probability law on actual exposure and both potential outcomes.
The observed outcome is the potential outcome at the actual exposure. -/
structure Model where
  mass : Bool → PotentialOutcomes → Rat
  mass_nonneg : ∀ exposure potential, 0 ≤ mass exposure potential
  mass_sum : (∑ exposure : Bool, ∑ potential : PotentialOutcomes, mass exposure potential) = 1

/-- The conditional event risk computed from the observed joint law.
The exposure row must have positive mass for this to be interpreted as a risk. -/
def observedRisk (joint : Bool → Bool → Rat) (exposure : Bool) : Rat :=
  joint exposure true / ∑ outcome : Bool, joint exposure outcome

def observedRiskDifference (joint : Bool → Bool → Rat) : Rat :=
  observedRisk joint true - observedRisk joint false

namespace Model

def assignmentMass (m : Model) (exposure : Bool) : Rat :=
  ∑ potential : PotentialOutcomes, m.mass exposure potential

def potentialMass (m : Model) (potential : PotentialOutcomes) : Rat :=
  ∑ exposure : Bool, m.mass exposure potential

/-- Joint probability of actual exposure and observed outcome, using consistency. -/
def observedJoint (m : Model) (exposure outcome : Bool) : Rat :=
  ∑ potential : PotentialOutcomes,
    if potential.outcome exposure = outcome then m.mass exposure potential else 0

/-- The outcome law when everyone is assigned the indicated exposure. -/
def interventionLaw (m : Model) (exposure outcome : Bool) : Rat :=
  ∑ potential : PotentialOutcomes,
    if potential.outcome exposure = outcome then m.potentialMass potential else 0

def interventionRisk (m : Model) (exposure : Bool) : Rat :=
  m.interventionLaw exposure true

/-- Average treatment effect for a binary outcome. -/
def ate (m : Model) : Rat :=
  m.interventionRisk true - m.interventionRisk false

/-- Assignment is independent of the pair of potential outcomes. -/
def Exchangeable (m : Model) : Prop :=
  ∀ exposure potential,
    m.mass exposure potential = m.assignmentMass exposure * m.potentialMass potential

/-- Each exposure has positive probability. -/
def Overlap (m : Model) : Prop := ∀ exposure, 0 < m.assignmentMass exposure

private theorem sum_outcome_mass (weights : PotentialOutcomes → Rat) (exposure : Bool) :
    (∑ outcome : Bool, ∑ potential : PotentialOutcomes,
      if potential.outcome exposure = outcome then weights potential else 0) =
    ∑ potential : PotentialOutcomes, weights potential := by
  rw [Finset.sum_comm]
  apply Finset.sum_congr rfl
  intro potential _
  cases potential.outcome exposure <;> simp [Fintype.univ_bool]

theorem assignmentMass_eq_observedJoint_sum (m : Model) (exposure : Bool) :
    m.assignmentMass exposure = ∑ outcome : Bool, m.observedJoint exposure outcome :=
  (sum_outcome_mass (m.mass exposure) exposure).symm

theorem observedJoint_nonneg (m : Model) (exposure outcome : Bool) :
    0 ≤ m.observedJoint exposure outcome := by
  apply Finset.sum_nonneg
  intro potential _
  split
  · exact m.mass_nonneg exposure potential
  · exact le_rfl

theorem observedJoint_sum (m : Model) :
    (∑ exposure : Bool, ∑ outcome : Bool, m.observedJoint exposure outcome) = 1 := by
  simp only [← assignmentMass_eq_observedJoint_sum]
  exact m.mass_sum

theorem interventionLaw_nonneg (m : Model) (exposure outcome : Bool) :
    0 ≤ m.interventionLaw exposure outcome := by
  apply Finset.sum_nonneg
  intro potential _
  split
  · exact Finset.sum_nonneg fun actual _ => m.mass_nonneg actual potential
  · exact le_rfl

theorem interventionLaw_sum (m : Model) (exposure : Bool) :
    (∑ outcome : Bool, m.interventionLaw exposure outcome) = 1 := by
  simp only [interventionLaw, sum_outcome_mass]
  unfold potentialMass
  rw [Finset.sum_comm]
  exact m.mass_sum

theorem observedJoint_eq_mul_interventionLaw (m : Model) (h : m.Exchangeable)
    (exposure outcome : Bool) :
    m.observedJoint exposure outcome = m.assignmentMass exposure * m.interventionLaw exposure outcome := by
  rw [observedJoint, interventionLaw, Finset.mul_sum]
  apply Finset.sum_congr rfl
  intro potential _
  by_cases heq : potential.outcome exposure = outcome <;> simp [heq, h exposure potential]

theorem observedRisk_eq_interventionRisk (m : Model) (h : m.Exchangeable)
    (exposure : Bool) (positive : 0 < m.assignmentMass exposure) :
    observedRisk m.observedJoint exposure = m.interventionRisk exposure := by
  rw [observedRisk, ← assignmentMass_eq_observedJoint_sum,
    m.observedJoint_eq_mul_interventionLaw h exposure true, interventionRisk]
  exact (div_eq_iff (ne_of_gt positive)).2 (mul_comm _ _)

/-- Exchangeable assignment and positive probability of each exposure identify
the average treatment effect as the difference in observed risks. -/
theorem ate_eq_observedRiskDifference (m : Model) (h : m.Exchangeable) (positive : m.Overlap) :
    m.ate = observedRiskDifference m.observedJoint := by
  simp only [ate, observedRiskDifference,
    m.observedRisk_eq_interventionRisk h true (positive true),
    m.observedRisk_eq_interventionRisk h false (positive false)]

end Model

namespace Examples

/-- Each actual exposure and observed outcome combination has joint mass 1/4.
The unobserved potential outcome is fixed to `favorsAlternative` under the
alternative exposure and its complement under the reference exposure. -/
def completionMass (favorsAlternative exposure : Bool) (potential : PotentialOutcomes) : Rat :=
  if potential.outcome (!exposure) = (if exposure then !favorsAlternative else favorsAlternative)
  then 1 / 4 else 0

def completion (favorsAlternative : Bool) : Model where
  mass := completionMass favorsAlternative
  mass_nonneg := by
    intro exposure potential
    unfold completionMass
    split_ifs <;> norm_num
  mass_sum := by
    cases favorsAlternative <;>
      norm_num [completionMass, PotentialOutcomes.outcome, Fintype.sum_prod_type, Fintype.univ_bool]

def positiveModel : Model := completion true
def negativeModel : Model := completion false

theorem completion_observedJoint (favorsAlternative exposure outcome : Bool) :
    (completion favorsAlternative).observedJoint exposure outcome = 1 / 4 := by
  cases favorsAlternative <;> cases exposure <;> cases outcome <;>
    norm_num [Model.observedJoint, completion, completionMass, PotentialOutcomes.outcome,
      Fintype.sum_prod_type, Fintype.univ_bool]

theorem completion_overlap (favorsAlternative : Bool) : (completion favorsAlternative).Overlap := by
  intro exposure
  rw [Model.assignmentMass_eq_observedJoint_sum]
  norm_num [completion_observedJoint, Fintype.univ_bool]

theorem same_observedJoint : positiveModel.observedJoint = negativeModel.observedJoint := by
  funext exposure outcome
  rw [positiveModel, negativeModel, completion_observedJoint, completion_observedJoint]

theorem completion_interventionRisk (favorsAlternative exposure : Bool) :
    (completion favorsAlternative).interventionRisk exposure =
      if exposure = favorsAlternative then 3 / 4 else 1 / 4 := by
  cases favorsAlternative <;> cases exposure <;>
    norm_num [Model.interventionRisk, Model.interventionLaw, Model.potentialMass,
      completion, completionMass, PotentialOutcomes.outcome, Fintype.sum_prod_type, Fintype.univ_bool]

theorem positiveModel_ate : positiveModel.ate = 1 / 2 := by
  norm_num [positiveModel, Model.ate, completion_interventionRisk]

theorem negativeModel_ate : negativeModel.ate = -(1 / 2) := by
  norm_num [negativeModel, Model.ate, completion_interventionRisk]

end Examples

/-- No calculation on the entire observed joint law recovers the average
treatment effect for all models with positive probability of each exposure. -/
theorem ate_not_identifiable_with_overlap :
    ¬ ∃ estimate : (Bool → Bool → Rat) → Rat,
      ∀ m : Model, m.Overlap → estimate m.observedJoint = m.ate := by
  rintro ⟨estimate, correct⟩
  have hpos := correct Examples.positiveModel (Examples.completion_overlap true)
  have hneg := correct Examples.negativeModel (Examples.completion_overlap false)
  rw [Examples.same_observedJoint, hneg, Examples.negativeModel_ate, Examples.positiveModel_ate] at hpos
  norm_num at hpos

theorem ate_not_identifiable :
    ¬ ∃ estimate : (Bool → Bool → Rat) → Rat, ∀ m : Model, estimate m.observedJoint = m.ate := by
  rintro ⟨estimate, correct⟩
  exact ate_not_identifiable_with_overlap ⟨estimate, fun m _ => correct m⟩

end NutriForm.Causality
