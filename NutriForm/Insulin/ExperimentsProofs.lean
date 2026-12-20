module
public import NutriForm.Insulin.Experiments
public import NutriForm.Insulin.ResponseProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin

theorem limit_bounds {a : Buffer} (h : a.valid) :
    0 ≤ a.limit ∧ a.limit ≤ a.ceiling := by
  obtain ⟨hc, hk, hi⟩ := h
  have hd : 0 < a.exposure + a.half := by positivity
  unfold Buffer.limit
  have hle : a.exposure / (a.exposure + a.half) ≤ 1 :=
    (div_le_one₀ hd).mpr (by linarith)
  exact ⟨by positivity, by simpa using mul_le_mul_of_nonneg_left hle hc⟩

/-- Worsening adipose insulin sensitivity weakly reduces the buffer's throughput. -/
theorem buffer_resistance {a : Buffer} {k : Rat} (h : a.valid) (hk : a.half ≤ k) :
    ({a with half := k} : Buffer).limit ≤ a.limit := by
  obtain ⟨hc, hh, hi⟩ := h
  unfold Buffer.limit
  exact mul_le_mul_of_nonneg_left (div_le_div_of_nonneg_left hi
    (add_pos_of_nonneg_of_pos hi hh) (add_le_add_right hk _)) hc

theorem matched_clamps :
    Paired.hepaticCase.required = 2 ∧ Paired.peripheralCase.required = 2 ∧
    Paired.hepaticCase.production = 3/2 ∧ Paired.peripheralCase.production = 0 ∧
    Paired.hepaticCase.disposal = 7/2 ∧ Paired.peripheralCase.disposal = 2 := by
  decide +kernel

/-- A single required infusion cannot recover both sensitivities, even for
fixed, known response scales and fixed positive insulin. -/
theorem infusion_not_identifying :
    ¬ ∃ recover : Rat → K50, ∀ k : K50, k.valid →
      recover (response Paired.scale k Paired.insulin).required = k := by
  rintro ⟨recover, h⟩
  have hl : recover Paired.hepaticCase.required = Paired.liver :=
    h _ (by unfold K50.valid; decide +kernel)
  have hp : recover Paired.peripheralCase.required = Paired.muscle :=
    h _ (by unfold K50.valid; decide +kernel)
  rw [matched_clamps.1] at hl
  rw [matched_clamps.2.1] at hp
  exact (by decide +kernel : Paired.liver ≠ Paired.muscle) (hl.symm.trans hp)

theorem production_increase {k l i j : Rat} (hk : 0 < k) (hl : 0 < l)
    (increase : liverFraction k i < liverFraction l j) : j * k < i * l := by
  have h : j / (2 * l) < i / (2 * k) := by
    by_contra! h
    exact increase.not_ge (max_le_max le_rfl (sub_le_sub_left h _))
  have cross := (div_lt_div_iff₀ (by positivity : 0 < 2 * l) (by positivity : 0 < 2 * k)).mp h
  linarith

/-- Hypothetical steady-state bridge from a fasting observation to this model.
The two group means are treated as representative inputs and the same positive
maximum production scale is assumed. The proof does not estimate a human K50. -/
theorem Brons.shift_required {k l : Rat} (hk : 0 < k) (hl : 0 < l)
    (increase : liverFraction k Brons.fastingControl < liverFraction l Brons.fastingOverfed) :
    Brons.requiredShift < l / k := by
  rw [Brons.requiredShift, div_lt_div_iff₀ (by decide +kernel : 0 < Brons.fastingControl) hk]
  simpa only [mul_comm] using production_increase hk hl increase

theorem Brons.fixed_response_fails {k : Rat} (hk : 0 < k) :
    ¬ liverFraction k Brons.fastingControl < liverFraction k Brons.fastingOverfed := by
  intro hi
  have h := Brons.shift_required hk hk hi
  rw [div_self hk.ne'] at h
  exact (by decide +kernel : 1 ≤ Brons.requiredShift).not_gt h

/-- When hepatic production is strictly positive and the scales are known, an
independent measurement of production disambiguates the two tissue responses. -/
theorem tracer_identifies {f : FluxScale} {a b : K50} {i : Rat}
    (hf : f.valid) (ha : a.valid) (hb : b.valid) (hi : 0 < i)
    (active : 0 < (response f a i).production)
    (hp : (response f a i).production = (response f b i).production)
    (hg : (response f a i).required = (response f b i).required) : a = b := by
  obtain ⟨hm, _, hr⟩ := hf
  obtain ⟨ah, ap⟩ := ha
  obtain ⟨bh, bp⟩ := hb
  unfold Flux.required at hg
  rw [hp] at hg
  have hd := sub_left_inj.mp hg
  simp only [response] at hp hd active
  have hfrac := mul_left_cancel₀ hm.ne' hp
  have hact := mul_left_cancel₀ hr.ne' (add_left_cancel hd)
  have posA : 0 < liverFraction a.hepatic i := pos_of_mul_pos_right active hm.le
  have posB : 0 < liverFraction b.hepatic i := hfrac ▸ posA
  simp only [liverFraction, lt_max_iff, lt_self_iff_false, false_or] at posA posB
  rw [liverFraction, liverFraction, max_eq_right posA.le, max_eq_right posB.le] at hfrac
  have hdiv := sub_right_inj.mp hfrac
  have hh := (div_eq_div_iff (by positivity : 2*a.hepatic ≠ 0)
    (by positivity : 2*b.hepatic ≠ 0)).mp hdiv
  have hh' : a.hepatic = b.hepatic := by linarith [mul_left_cancel₀ hi.ne' hh]
  have hq := (div_eq_div_iff (by positivity : i*i+a.peripheral*a.peripheral ≠ 0)
    (by positivity : i*i+b.peripheral*b.peripheral ≠ 0)).mp hact
  have hsq := mul_left_cancel₀ (by positivity : i*i ≠ 0) hq
  have hp' : a.peripheral = b.peripheral := by
    have eq : (a.peripheral - b.peripheral) * (a.peripheral + b.peripheral) = 0 := by
      nlinarith
    exact sub_eq_zero.mp ((mul_eq_zero.mp eq).resolve_right (by positivity))
  cases a; cases b
  simp_all

/-- A positive surplus need not shift either K50 under the overflow hypothesis.
This holds for any initial adipose level, provided the other pool starts empty
and both storage constraints accommodate the surplus. -/
theorem buffered_surplus {m : Model} {s : Stores} {net limit : Rat}
    (ho : s.other = 0) (hn : 0 ≤ net) (hl : net ≤ limit)
    (hc : net ≤ m.storage.capacity - s.adipose) :
    shift m.referenceK m.gain (Driver.overflow.signal (allocate m.storage s net limit)) =
      m.referenceK := by
  simp [Driver.signal, allocate, hn, min_eq_left (le_min hl hc), ho, shift]

/-- At sufficiently high insulin concentrations the production signal cannot
distinguish different hepatic sensitivities even if a tracer is available. -/
theorem saturation_masks_liver_effect (f : FluxScale) {a b : K50} {i : Rat}
    (ha : a.valid) (hb : b.valid) (ea : 2 * a.hepatic ≤ i)
    (eb : 2 * b.hepatic ≤ i) (hp : a.peripheral = b.peripheral) :
    response f a i = response f b i := by
  simp [response, (full_suppression_iff ha.1).mpr ea,
    (full_suppression_iff hb.1).mpr eb, hp]

/-- A discrepancy test on the reported 26% rise in fasting production. -/
theorem Brons.rise_robust_iff {e : Rat} (he : 0 ≤ e) :
    (∀ x, |x - Brons.reportedHGPRise| ≤ e → 0 < x) ↔ e < 26 := by
  simp only [Brons.reportedHGPRise, abs_le]
  constructor
  · intro h
    linarith [h (26 - e) ⟨by linarith, by linarith⟩]
  · intro h x hbound
    linarith [hbound.1]

/-- Raising insulin at fixed half-responses weakly lowers liver output and raises
the stimulated disposal fraction. The floor prevents strictly decreasing output. -/
theorem insulin_order {k i j : Rat} (hk : 0 < k) (hi : 0 ≤ i) (hij : i ≤ j) :
    liverFraction k j ≤ liverFraction k i ∧ activation k i ≤ activation k j := by
  constructor
  · exact max_le_max le_rfl (sub_le_sub_left (div_le_div_of_nonneg_right hij (by positivity)) _)
  · have hj := hi.trans hij
    apply (div_le_div_iff₀ (by positivity : 0 < i*i + k*k) (by positivity : 0 < j*j + k*k)).mpr
    linarith [mul_le_mul_of_nonneg_right (mul_self_le_mul_self hi hij) (mul_self_nonneg k)]

/-- A lower daily throughput shifts the same surplus to the other pool.
Capacity and the starting state must be held fixed in this comparison. -/
theorem storage_limit_order (m : Storage) (s : Stores) {net x y : Rat}
    (hn : 0 ≤ net) (h : x ≤ y) :
    (allocate m s net x).adipose ≤ (allocate m s net y).adipose ∧
    (allocate m s net y).other ≤ (allocate m s net x).other := by
  have dep := min_le_min (le_refl net) (min_le_min h (le_refl (m.capacity - s.adipose)))
  simp only [allocate, hn]
  exact ⟨add_le_add_right dep _, add_le_add_right (sub_le_sub_left dep _) _⟩

namespace Brons

theorem robust_iff (e a : Rat) :
    robust e a = true ↔
      (0 ≤ e ∧ ∀ x, |x - reportedHGPRise| ≤ e → 0 < x) ∧
      (0 ≤ a ∧ ∀ i j, |i - fastingControl| ≤ a → |j - fastingOverfed| ≤ a → i ≤ j) := by
  simp only [robust, decide_eq_true_eq, abs_le]
  constructor
  · rintro ⟨he, h, ha, ha'⟩
    exact ⟨⟨he, fun _ hx => by linarith [hx.1]⟩,
      ⟨ha, fun _ _ hi hj => by linarith [hi.2, hj.1]⟩⟩
  · rintro ⟨⟨he, hr⟩, ⟨ha, hs⟩⟩
    have low := hr (reportedHGPRise - e) ⟨by linarith, by linarith⟩
    exact ⟨he, by linarith, ha, hs (fastingControl + a) (fastingOverfed - a) ⟨by linarith, by linarith⟩ ⟨by linarith, by linarith⟩⟩

/-- Even allowing errors in both arm means, a fixed response cannot give
strictly higher production under the stated bridge when the check passes. -/
theorem robust_excludes_fixed {e a i j k : Rat} (h : robust e a = true)
    (hi : |i - fastingControl| ≤ a) (hj : |j - fastingOverfed| ≤ a)
    (hi0 : 0 ≤ i) (hk : 0 < k) :
    ¬ liverFraction k i < liverFraction k j :=
  (insulin_order hk hi0 (((robust_iff e a).mp h).2.2 i j hi hj)).1.not_gt

/-- A common positive production scale cancels from the fractional increase.
No fixed hepatic K50 can obey all three bounded observations simultaneously. -/
theorem incompatible {e a i j k rise : Rat} (h : robust e a = true)
    (hi : |i - fastingControl| ≤ a) (hj : |j - fastingOverfed| ≤ a)
    (hr : |rise - reportedHGPRise| ≤ e) (hi0 : 0 ≤ i) (hk : 0 < k)
    (basal : 0 < liverFraction k i) :
    liverFraction k j ≠ liverFraction k i * (1 + rise / 100) := by
  intro heq
  have pos := ((robust_iff e a).mp h).1.2 _ hr
  apply robust_excludes_fixed h hi hj hi0 hk
  rw [heq]
  exact lt_mul_of_one_lt_right basal (lt_add_of_pos_right _ (by positivity))

end Brons
end NutriForm.Insulin
