module

public import NutriForm.Insulin.Calibration
public import NutriForm.Insulin.ResponseProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Feeding

theorem matched_energy (a : Arm) (kcal : Rat) : (a.packet kcal).energy = kcal := by
  cases a <;> simp only [Arm.packet, Packet.energy] <;> ring

theorem secretion_mono {b : Pancreas} (hb : b.valid) {x y : Rat}
    (hx : 0 ≤ x) (hxy : x ≤ y) : b.secretion x ≤ b.secretion y := by
  obtain ⟨_, hr, hk, _⟩ := hb
  have hy := hx.trans hxy
  unfold Pancreas.secretion
  apply add_le_add_right
  apply mul_le_mul_of_nonneg_left _ hr
  apply (div_le_div_iff₀ (by positivity : 0 < b.halfGrams + x)
    (by positivity : 0 < b.halfGrams + y)).mpr
  nlinarith

theorem suppress_release {maximum i j : Rat} (hm : 0 ≤ maximum)
    (hi : 0 ≤ i) (hij : i ≤ j) : lipolysis maximum j ≤ lipolysis maximum i := by
  exact mul_le_mul_of_nonneg_left (div_le_div_of_nonneg_left (by decide)
    (by positivity) (add_le_add_right hij _)) hm

/-- All four retained streams account for the entire net input exactly once. -/
theorem partition_exact (b : Pancreas) (r : Routing) {p : Packet} (hp : p.valid)
    (e : Rat) : (partition b r p e).retained = e := by
  have h := hp.2.2.2.2.ne'
  simp only [Flows.retained, partition]
  field_simp
  unfold Packet.energy
  ring

theorem partition_nonneg {b : Pancreas} {r : Routing} {p : Packet} {e : Rat}
    (hb : b.valid) (hr : r.valid) (hp : p.valid) (he : 0 ≤ e) :
    let f := partition b r p e
    0 ≤ f.secretion ∧ 0 ≤ f.insulin ∧ 0 ≤ f.released ∧
    0 ≤ f.saturated ∧ 0 ≤ f.unsaturated ∧ 0 ≤ f.dnl ∧ 0 ≤ f.spared := by
  obtain ⟨h0, hv, hk, hc, hw, _⟩ := hb
  obtain ⟨hg, hs, hu, hm, hE⟩ := hp
  have hstim : 0 ≤ b.stimulus p := by unfold Pancreas.stimulus; positivity
  have hsec : 0 ≤ b.secretion (b.stimulus p) := by unfold Pancreas.secretion; positivity
  have hi : 0 ≤ b.insulin p := div_nonneg hsec hc.le
  have hskew : -1 ≤ 9 * (p.saturated - p.unsaturated) / p.energy := by
    apply (le_div_iff₀ hE).mpr
    unfold Packet.energy
    linarith
  have ht := mul_le_mul_of_nonneg_left hskew hr.2.1
  have hgain : 0 ≤ 1 + r.tilt * (9 * (p.saturated - p.unsaturated) / p.energy) := by
    linarith [hr.2.2]
  simp only [partition, lipolysis]
  exact ⟨hsec, hi, by positivity, by positivity, by positivity, by positivity, by positivity⟩

theorem transfer_balance (s : Pools) (f : Flows) (r : Routing) (n : Nat) :
    (advance s f r n).total = s.total + n * f.retained := by
  unfold Pools.total advance
  dsimp only
  ring

theorem tissue_valid {s : Pools} (hs : s.valid) : (tissueK s).valid := by
  obtain ⟨_, hl, hm⟩ := hs
  norm_num [K50.valid, tissueK, referenceK, baseline]; constructor <;> linarith

theorem feed_balance {b : Pancreas} {r : Routing} {s : Pools} {p : Packet}
    {e i : Rat} {n : Nat} {x : Result} (ok : feed b r s p e n i = some x) :
    x.pools.valid ∧ x.pools.total = s.total + n * e ∧ x.k.valid ∧
      0 ≤ x.clamp.production ∧ x.clamp.production ≤ illustration.fluxScale.maxProduction ∧
      illustration.fluxScale.basalDisposal ≤ x.clamp.disposal ∧
      x.clamp.disposal < illustration.fluxScale.basalDisposal + illustration.fluxScale.stimulatedReserve := by
  unfold feed at ok
  split at ok
  · rename_i h
    obtain ⟨_, _, _, hp, _, _, hi⟩ := h
    dsimp only at ok
    split at ok
    · rename_i hv
      injection ok with eq
      subst x
      exact ⟨hv, by simp only [transfer_balance, partition_exact b r hp], tissue_valid hv,
        flux_bounds (by unfold FluxScale.valid; decide +kernel) (tissue_valid hv) hi⟩
    · contradiction
  · contradiction

/-- Under the common-retention hypothesis only net energy matters for liver lipid. -/
theorem equal_liver_rate (b : Pancreas) {p : Packet} (hp : p.valid) (e : Rat) :
    (partition b equalLiver p e).liverNet equalLiver = e / 100 := by
  have h := partition_exact b equalLiver hp e
  unfold Flows.retained at h
  simp only [Flows.liverNet, equalLiver] at *
  linarith

namespace Luukkonen

theorem calibration_replay :
    calibrated 1 = some observed ∧ calibrated (1/2) = some observed := by
  decide +kernel

/-- Same trial readout, distinct composition effects at maintenance. -/
theorem matched_transfer :
    ((fitted 1).bind fun r => predict r sat 0 days) = some (208/11) ∧
    ((fitted (1/2)).bind fun r => predict r sat 0 days) = some (104/11) := by
  decide +kernel

theorem no_unique_transfer :
    ¬ ∃ extrapolate : Targets → Rat, ∀ r : Routing, replay r = some observed →
      predict r sat 0 days = some (extrapolate observed) := by
  rintro ⟨f, hf⟩
  have h (x : Rat) (hx : calibrated x = some observed) :
      ((fitted x).bind fun r => predict r sat 0 days) = some (f observed) := by
    unfold calibrated at hx
    cases he : fitted x with
    | none => simp [he] at hx
    | some r => exact hf r (by simpa [he] using hx)
  have heq := (h 1 calibration_replay.1).trans (h (1/2) calibration_replay.2).symm
  rw [matched_transfer.1, matched_transfer.2] at heq
  exact (by decide +kernel : (208/11 : Rat) ≠ 104/11) (Option.some.inj heq)

theorem common_iff (e : Rat) :
    commonCompatible e = true ↔ ∃ x : Rat,
      |x - observed.satChange| ≤ e ∧ |x - observed.unsatChange| ≤ e := by
  simp only [commonCompatible, observed, abs_le]
  constructor
  · intro h
    have hh := of_decide_eq_true h
    exact ⟨35, ⟨by linarith, by linarith⟩, ⟨by linarith, by linarith⟩⟩
  · rintro ⟨_, ⟨a,b⟩, ⟨c,d⟩⟩
    apply decide_eq_true; constructor <;> linarith

end Luukkonen
open Luukkonen

/-- Conditional pure-glucose extrapolation with 600 kcal/day retained. -/
theorem glucose_opposite_signs :
    ((Johnston.projection 1 600).map fun x => decide (x < 0)) = some true ∧
    Johnston.positive (1/2) 600 = some true := by decide +kernel

theorem glucose_disagreement :
    Johnston.positive 1 600 = some false ∧ Johnston.positive (1/2) 600 = some true ∧
    0 < Johnston.reportedAbsoluteChange := by decide +kernel

/-- Two admissible fits have identical trial endpoints but disagree even on
the sign test. A function of those three endpoints cannot resolve it. -/
theorem glucose_sign_not_identified :
    ¬ ∃ classify : Targets → Bool, ∀ x : Rat, calibrated x = some observed →
      Johnston.positive x 600 = some (classify observed) := by
  rintro ⟨classify, h⟩
  have heq := (h 1 calibration_replay.1).trans (h (1/2) calibration_replay.2).symm
  rw [glucose_disagreement.1, glucose_disagreement.2.1] at heq
  contradiction

theorem glycerol_contrast :
    (9 * (sat.saturated - sat.unsaturated) / sat.energy -
     9 * (unsat.saturated - unsat.unsaturated) / unsat.energy) * tilt =
      satGlycerol - unsatGlycerol := by decide +kernel

theorem common_threshold (e : Rat) :
    commonCompatible e = true ↔ 20 ≤ e := by
  rw [common_iff]
  simp only [observed, abs_le]
  constructor
  · rintro ⟨x, ⟨a,b⟩, ⟨c,d⟩⟩
    linarith
  · intro h
    exact ⟨35, ⟨by linarith, by linarith⟩, ⟨by linarith, by linarith⟩⟩


theorem glucose_rate (r : Routing) {x : Rat} (hx : 0 < x) :
    (partition pancreas r (Arm.glucose.packet x) x).liverNet r =
      x * (glucoseRetention r - 100 * r.released / (500 + 2*x)) := by
  have hr : lipolysis 200 (pancreas.insulin (Arm.glucose.packet x)) =
      100 * (500 + x) / (500 + 2*x) := by
    simp only [lipolysis, Pancreas.insulin, Pancreas.secretion, Pancreas.stimulus, pancreas,
      Arm.packet, mul_zero, add_zero]
    field_simp
    ring
  simp only [Flows.liverNet, partition, matched_energy, div_self hx.ne']
  simp only [Arm.packet, sub_self, mul_zero, zero_div, add_zero, mul_one, zero_mul,
    zero_add]
  rw [show lipolysis 200 (pancreas.insulin (Packet.mk (x/4) 0 0 0)) = _ from hr]
  unfold glucoseRetention
  field_simp
  ring

/-- A sign switch in the equations, not an intake recommendation. -/
theorem glucose_cutoff_iff {r : Routing} {x cutoff : Rat} (hx : 0 < x)
    (hc : glucoseCutoff r = some cutoff) :
    0 < (partition pancreas r (Arm.glucose.packet x) x).liverNet r ↔ cutoff < x := by
  unfold glucoseCutoff at hc
  split at hc
  · rename_i hp
    injection hc with he
    subst cutoff
    rw [glucose_rate r hx, mul_pos_iff_of_pos_left hx, sub_pos,
      div_lt_iff₀ (by positivity : 0 < 500 + 2*x)]
    rw [div_lt_iff₀ (by decide : (0:Rat) < 2), sub_lt_iff_lt_add, div_lt_iff₀ hp]
    constructor <;> intro h <;> linarith
  · contradiction

end NutriForm.Insulin.Feeding
