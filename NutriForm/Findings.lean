module

public import NutriForm.EvidenceProofs
public import NutriForm.Questions
public import NutriForm.Protocols
public import NutriForm.HallProofs

public section

namespace NutriForm.Hall

theorem refutes_iff (studies : List Experiment) :
    refutes studies = true ↔ ¬ EmpiricalNecessity (eligible studies) := by
  simp only [refutes, List.any_eq_true]
  constructor
  · rintro ⟨arm, hm, hw⟩
    exact empirical_necessity_refuted hm hw
  · intro hn
    by_contra h
    apply hn
    intro arm hm reduction positive
    by_contra unrestricted
    exact h ⟨arm, hm, arm.isEmpiricalCounterexample_correct.mpr ⟨reduction, positive, unrestricted⟩⟩

theorem screened : eligible experiments = hall2015Arms := by rfl

theorem necessity_refuted : ¬ EmpiricalNecessity (eligible experiments) :=
  (refutes_iff experiments).mp (by decide +kernel)

theorem robust_iff (e c : Rat) :
    robust e c = true ↔
      (0 ≤ e ∧ ∀ x, WithinAbsoluteError hall2015ReducedFat e x → 0 < x) ∧
      (0 ≤ c ∧ ∀ d, WithinCarbohydrateError hall2015ReducedFat c d → 0 ≤ d) := by
  have h : hall2015ReducedFat.interventionCarbGramsPerDay -
      hall2015ReducedFat.baselineCarbGramsPerDay = 2 := by decide +kernel
  rw [hall2015_carbohydrate_threshold, robust, Bool.and_eq_true, h, decide_eq_true_eq,
    Arm.guaranteesPositiveLoss_correct]

/-- Re-express the necessary condition using total DXA loss rather than a rate.
Only the reduced-fat witness is required for this implication. -/
theorem dxa_counterexample :
    ¬ (hall2015ReducedFat.controlledEnergyReduction → 0 < dxaLoss →
       hall2015ReducedFat.carbohydrateRestricted) := by
  unfold Arm.controlledEnergyReduction Arm.carbohydrateRestricted
  decide +kernel

/-- A bridge assumption for reconciling the two measurements. Both errors must
cover all sources of discrepancy including timing and analysis-population differences. -/
def CommonLoss (b d x : Rat) : Prop :=
  |x - balanceLoss| ≤ b ∧ |x - dxaLoss| ≤ d

theorem common_exact (b d : Rat) :
    ExactBounds (CommonLoss b d) (some (commonRange b d)) := by
  intro x
  change CommonLoss b d x ↔ (commonRange b d).lower ≤ x ∧ x ≤ (commonRange b d).upper
  simp only [CommonLoss, abs_le, commonRange, max_le_iff, le_min_iff]
  constructor <;> rintro ⟨⟨a,c⟩, ⟨e,f⟩⟩ <;> constructor <;> constructor <;> linarith

theorem reconciliation_threshold (b d : Rat) (hb : 0 ≤ b) (hd : 0 ≤ d) :
    (∃ x, CommonLoss b d x) ↔ 125 ≤ b + d := by
  have diff : dxaLoss - balanceLoss = 125 := by decide +kernel
  constructor
  · rintro ⟨x, h⟩
    rw [CommonLoss, abs_le, abs_le] at h
    linarith [h.1.2, h.2.1]
  · intro h
    refine ⟨(commonRange b d).lower, (common_exact b d _).mpr ⟨le_rfl, ?_⟩⟩
    simp only [commonRange, max_le_iff, le_min_iff]
    constructor <;> constructor <;> linarith

end NutriForm.Hall

namespace NutriForm.Evidence

/-- Statements about the directions of the transcribed estimates and confidence
intervals. Each list follows the source order in Library.lean. -/
theorem insulin_comparisons :
    insulin.map Record.point = [.above, .below, .below, .below, .below] ∧
    insulin.map Record.intervalPosition =
      [none, none, some .below, some .below, some .below] := by decide +kernel

theorem events_and_mortality :
    cardiovascular.map Record.intervalPosition =
      [some .below, some .overlaps, some .below] := by decide +kernel

theorem sunscreen_endpoints :
    sunlight.map Record.intervalPosition =
      [some .below, some .overlaps, some .below] := by decide +kernel

theorem meat_associations :
    meat.map Record.intervalPosition = [some .below, some .below, some .below] ∧
    meat.map (fun r => r.source.design) = [.cohort, .cohort, .cohort] := by decide +kernel

theorem meat_trial_directions :
    meatTrial.map Record.point = [.above, .above, .above, .above] := by decide +kernel

theorem twin_comparisons :
    plants.map Record.intervalPosition = [some .below, some .below] := by decide +kernel

theorem weight_comparisons :
    macros.map Record.point = [.above, .overlaps, .above, .above] ∧
    macros.map Record.intervalPosition = [none, none, none, some .overlaps] := by decide +kernel

theorem lipid_directions : ketoTG.point = .below ∧ ketoLDL.point = .above := by decide +kernel

end NutriForm.Evidence

namespace NutriForm.Evidence

/-- Two possible assignments of a scalar to every scope agree wherever a report
is recorded. This says nothing about measurement validity or causal sufficiency. -/
def AgreeOn (rs : List Record) (a b : Scope → Rat) : Prop :=
  ∀ r ∈ rs, a r.scope = b r.scope

/-- An outcome with no matching scope is free to vary without an extra bridge.
The completions preserve any given assignment on all observed scopes. -/
theorem missing_scope_not_identified (rs : List Record) (q : Claim)
    (missing : matching rs q = []) (base : Scope → Rat) (lo hi : Rat)
    (hl : lo < q.threshold) (hh : q.threshold ≤ hi) :
    ∃ a b : Scope → Rat, AgreeOn rs base a ∧ AgreeOn rs base b ∧
      a q.scope < q.threshold ∧ q.threshold ≤ b q.scope := by
  let assign (y : Rat) (s : Scope) := if s = q.scope then y else base s
  have preserve (y : Rat) : AgreeOn rs base (assign y) := by
    intro r hr
    have ne : r.scope ≠ q.scope := by
      intro he
      have hm := (mem_matching rs q r).mpr ⟨hr, he⟩
      simp [missing] at hm
    simp [assign, ne]
  exact ⟨assign lo, assign hi, preserve lo, preserve hi, by simpa [assign] using hl,
    by simpa [assign] using hh⟩

end NutriForm.Evidence
