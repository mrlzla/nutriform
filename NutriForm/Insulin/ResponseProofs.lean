module

public import NutriForm.Insulin.Response
public import NutriForm.Insulin.StorageProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Positivity
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin

theorem signal_bounds {m : Storage} {s : Stores} (hs : s.valid m) (d : Driver) :
    0 ≤ d.signal s ∧ d.signal s ≤ s.total := by
  obtain ⟨ha, _, ho⟩ := hs
  cases d <;> simp only [Driver.signal, Stores.total] <;> constructor <;> linarith

theorem shift_mono {b : K50} {c : Coupling} (hb : b.valid) (hc : c.valid)
    {x y : Rat} (h : x ≤ y) :
    (shift b c x).hepatic ≤ (shift b c y).hepatic ∧
    (shift b c x).peripheral ≤ (shift b c y).peripheral := by
  constructor
  · exact mul_le_mul_of_nonneg_left (add_le_add_right
      (div_le_div_of_nonneg_right (mul_le_mul_of_nonneg_left h hc.1) (by decide)) _) hb.1.le
  · exact mul_le_mul_of_nonneg_left (add_le_add_right
      (div_le_div_of_nonneg_right (mul_le_mul_of_nonneg_left h hc.2) (by decide)) _) hb.2.le

theorem shift_valid {b : K50} {c : Coupling} (hb : b.valid) (hc : c.valid)
    {x : Rat} (hx : 0 ≤ x) : (shift b c x).valid := by
  have h := shift_mono hb hc hx
  simp [shift] at h
  exact ⟨hb.1.trans_le h.1, hb.2.trans_le h.2⟩

theorem fraction_bounds {k i : Rat} (hk : 0 < k) (hi : 0 ≤ i) :
    0 ≤ liverFraction k i ∧ liverFraction k i ≤ 1 ∧
    0 ≤ activation k i ∧ activation k i < 1 := by
  have hd : 0 < i * i + k * k := by positivity
  exact ⟨le_max_left _ _, max_le zero_le_one (sub_le_self _ (by positivity)),
    div_nonneg (by positivity) hd.le, (div_lt_one₀ hd).mpr (by nlinarith)⟩

/-- Tissue-specific half-response parameters have their stated interpretation. -/
theorem half_response {k : Rat} (hk : 0 < k) :
    liverFraction k k = 1/2 ∧ activation k k = 1/2 := by
  have h : k / (2 * k) = 1 / 2 := by field_simp
  have hd : 0 < k * k + k * k := by positivity
  unfold liverFraction activation
  rw [h, max_eq_right (by norm_num : (0 : Rat) ≤ 1 - 1/2)]
  exact ⟨by norm_num, (div_eq_iff hd.ne').mpr (by ring)⟩

theorem full_suppression_iff {k i : Rat} (hk : 0 < k) :
    liverFraction k i = 0 ↔ 2 * k ≤ i := by
  have hd : 0 < 2 * k := by positivity
  rw [liverFraction, max_eq_left_iff, sub_nonpos, le_div_iff₀ hd, one_mul]

theorem flux_bounds {f : FluxScale} {k : K50} {i : Rat}
    (hf : f.valid) (hk : k.valid) (hi : 0 ≤ i) :
    0 ≤ (response f k i).production ∧ (response f k i).production ≤ f.maxProduction ∧
    f.basalDisposal ≤ (response f k i).disposal ∧
    (response f k i).disposal < f.basalDisposal + f.stimulatedReserve := by
  obtain ⟨h0, h1, _⟩ := fraction_bounds hk.1 hi
  obtain ⟨_, _, a0, a1⟩ := fraction_bounds hk.2 hi
  have hp := mul_le_mul_of_nonneg_left h1 hf.1.le
  have hd := mul_lt_mul_of_pos_left a1 hf.2.2
  simp only [response]
  exact ⟨mul_nonneg hf.1.le h0, by simpa using hp,
    le_add_of_nonneg_right (mul_nonneg hf.2.2.le a0), by simpa using hd⟩

theorem steady_iff (f : Flux) (infusion : Rat) :
    f.net infusion = 0 ↔ infusion = f.required := by
  unfold Flux.net Flux.required
  constructor <;> intro h <;> linarith

/-- With glucose and insulin held fixed, the stronger resistance driver weakly
raises hepatic production, lowers disposal and lowers required infusion. -/
theorem driver_order {m : Model} (hm : m.valid) {x y i : Rat}
    (hx : 0 ≤ x) (hxy : x ≤ y) (hi : 0 ≤ i) :
    let a := response m.fluxScale (shift m.referenceK m.gain x) i
    let b := response m.fluxScale (shift m.referenceK m.gain y) i
    a.production ≤ b.production ∧ b.disposal ≤ a.disposal ∧ b.required ≤ a.required := by
  obtain ⟨_, hb, hc, hp, _, hr⟩ := hm
  let k := shift m.referenceK m.gain x
  let l := shift m.referenceK m.gain y
  have hk : k.valid := shift_valid hb hc hx
  have hl : l.valid := shift_valid hb hc (hx.trans hxy)
  have ho : k.hepatic ≤ l.hepatic ∧ k.peripheral ≤ l.peripheral := shift_mono hb hc hxy
  have higher : liverFraction k.hepatic i ≤ liverFraction l.hepatic i := by
    apply max_le_max le_rfl
    exact sub_le_sub_left (div_le_div_of_nonneg_left hi (mul_pos (by decide) hk.1)
      (mul_le_mul_of_nonneg_left ho.1 (by decide))) _
  have lower : activation l.peripheral i ≤ activation k.peripheral i := by
    have hpos := hk.2
    exact div_le_div_of_nonneg_left (mul_nonneg hi hi) (by positivity)
      (add_le_add_right (mul_self_le_mul_self hpos.le ho.2) _)
  have prod := mul_le_mul_of_nonneg_left higher hp.le
  have disp := mul_le_mul_of_nonneg_left lower hr.le
  simp only [response, Flux.required]
  exact ⟨prod, by exact add_le_add_right disp _, sub_le_sub (add_le_add_right disp _) prod⟩

/-- Accepted simulations preserve energy and produce physically bounded clamp fluxes. -/
theorem simulate_invariants {m : Model} {d : Driver} {s : Stores}
    {plan : List (Day × Nat)} {i : Rat} {p : Probe}
    (h : simulate m d s plan i = some p) :
    p.stores.valid m.storage ∧ p.stores.total = s.total + planNet plan ∧
    p.k.valid ∧ 0 ≤ p.flux.production ∧ p.flux.production ≤ m.fluxScale.maxProduction ∧
    m.fluxScale.basalDisposal ≤ p.flux.disposal ∧
    p.flux.disposal < m.fluxScale.basalDisposal + m.fluxScale.stimulatedReserve := by
  cases hh : run m.storage s plan with
  | none => simp [simulate, hh] at h
  | some t =>
    have hprobe : probe m d t i = some p := by simpa [simulate, hh] using h
    unfold probe at hprobe
    split at hprobe
    · rename_i hv
      obtain ⟨hm, ht, hi⟩ := hv
      have hk := shift_valid hm.2.1 hm.2.2.1 (signal_bounds ht d).1
      injection hprobe with he
      subst p
      exact ⟨ht, (run_invariants hh).2, hk, flux_bounds hm.2.2.2 hk hi⟩
    · contradiction

end NutriForm.Insulin
