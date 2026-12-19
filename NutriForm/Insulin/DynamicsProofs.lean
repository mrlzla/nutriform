module
public import NutriForm.Insulin.Dynamics
public import NutriForm.Insulin.FeedingProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.Dynamics

theorem bounded_limits {limit : Rat} (h : 0 ≤ limit) (x : Rat) :
    0 ≤ bounded limit x ∧ bounded limit x ≤ limit :=
  ⟨le_min h (le_max_left ..), min_le_left ..⟩

theorem export_limits {p : Settings} {l : Rat} (hp : p.valid) (hl : 0 ≤ l) :
    0 ≤ hepaticExport p l ∧ hepaticExport p l ≤ l ∧ hepaticExport p l ≤ p.exportLimit := by
  have he := bounded_limits (le_min hl hp.2.2.2.1) (grid (l * p.exportFraction))
  exact ⟨he.1, le_min_iff.mp he.2⟩

theorem secretion_mono {p : Settings} (hp : p.valid) {x y : Rat} (h : x ≤ y) :
    secretion p x ≤ secretion p y := by
  apply min_le_min le_rfl
  apply max_le_max le_rfl
  apply mul_le_mul_of_nonneg_left _ (by decide +kernel)
  apply add_le_add_right
  exact div_le_div_of_nonneg_right (mul_le_mul_of_nonneg_left (sub_le_sub_right h _)
    hp.2.2.2.2.2.2.1) (by decide +kernel)

/-- Local rounding tolerance for any quantized signal, not a global error estimate. -/
theorem grid_error (x : Rat) : |grid x - x| ≤ 1/2000 := by
  let z := 1000*x + 1/2
  have h := Rat.floor_le z
  have h' := Rat.lt_floor_add_one z
  rw [Int.cast_add, Int.cast_one] at h'
  change |(z.floor : Rat) / 1000 - x| ≤ 1/2000
  unfold z at *
  rw [abs_le]
  constructor <;> linarith

theorem grid_mono {x y : Rat} (h : x ≤ y) : grid x ≤ grid y := by
  unfold grid
  apply div_le_div_of_nonneg_right _ (by decide)
  exact Rat.intCast_le_intCast.mpr (Rat.floor_monotone
    (add_le_add_left (mul_le_mul_of_nonneg_left h (by decide)) _))

theorem feedback_mono {p : Settings} (hp : p.valid) (s : State) {x y : Rat} (h : x ≤ y) :
    insulinNext p {s with glucose := x} ≤ insulinNext p {s with glucose := y} := by
  apply grid_mono
  apply div_le_div_of_nonneg_right _ (by decide)
  exact add_le_add_right (div_le_div_of_nonneg_right (secretion_mono hp h)
    (by decide +kernel)) _

theorem export_mono {p : Settings} (hp : p.valid) {x y : Rat} (h : x ≤ y) :
    hepaticExport p x ≤ hepaticExport p y :=
  min_le_min (min_le_min h le_rfl)
    (max_le_max le_rfl (grid_mono (mul_le_mul_of_nonneg_right h hp.2.1)))

theorem dnl_iff (p : Settings) (s : State) (u : Input) :
    0 < (carbohydrate p s u).dnl ↔ p.glycogenCap < (carbohydrate p s u).beforeDNL s := by
  let c := carbohydrate p s u
  change 0 < max 0 (c.beforeDNL s - p.glycogenCap) ↔ _
  simp [sub_pos, c]

/-- Storage is bounded even before the runtime guard. Excess carbohydrate
flows into the DNL ledger rather than disappearing at the capacity limit. -/
theorem carb_limits {p : Settings} {s : State} {u : Input}
    (hp : p.valid) (hs : s.valid p) (hu : u.valid) :
    let c := carbohydrate p s u
    0 ≤ c.oxidized ∧ c.oxidized ≤ u.demand ∧ 0 ≤ c.dnl ∧
      0 ≤ c.beforeDNL s - c.dnl ∧ c.beforeDNL s - c.dnl ≤ p.glycogenCap := by
  let c := carbohydrate p s u
  have hg := hs.2.2.1
  have rel : 0 ≤ c.release ∧ c.release ≤ s.glycogen := bounded_limits hg _
  have supply : 0 ≤ s.glucose + u.carb + c.release :=
    add_nonneg (add_nonneg hs.2.2.2.2.1 hu.1) rel.1
  have uptake : 0 ≤ c.uptake := (bounded_limits supply _).1
  have ha := add_nonneg (sub_nonneg.mpr rel.2) uptake
  have burn : 0 ≤ c.oxidized ∧ c.oxidized ≤ min u.demand (s.glycogen - c.release + c.uptake) :=
    bounded_limits (le_min hu.2.2.2 ha) _
  have hb : 0 ≤ c.beforeDNL s := sub_nonneg.mpr (le_min_iff.mp burn.2).2
  have hd : c.dnl = max 0 (c.beforeDNL s - p.glycogenCap) := rfl
  refine ⟨burn.1, (le_min_iff.mp burn.2).1, ?_, ?_, ?_⟩
  · exact hd.symm ▸ le_max_left _ _
  · exact sub_nonneg.mpr (hd.symm ▸ max_le hb (sub_le_self _ hp.1))
  · exact sub_le_comm.mp (hd.symm ▸ le_max_right _ _)

/-- Within the fixed expenditure budget each extra unit of carbohydrate
oxidation displaces one unit of fat oxidation. -/
theorem oxidation_balance (p : Settings) (s : State) (u : Input) (c : CarbFlux) :
    c.oxidized + (turnover p s u c).oxidized = u.demand := by
  simp only [turnover, LipidFlux.oxidized]
  ring

theorem vldl_balance (s : State) (u : Input) (c : CarbFlux) (f : LipidFlux) :
    (advance s u c f).lipid.liver + (advance s u c f).vldl =
    s.lipid.liver + s.vldl + f.liverIn + c.dnl - f.liverOx - f.cleared := by
  simp only [advance]
  ring

/-- All internal transfers cancel algebraically, including quantized control
signals, export, re-esterification and conversion of carbohydrate to lipid. -/
theorem ledger (p : Settings) (s : State) (u : Input) (c : CarbFlux) :
    (advance s u c (turnover p s u c)).total = s.total + u.net := by
  simp only [advance, turnover, State.total, Feeding.Pools.total, CarbFlux.beforeDNL, Input.net]
  ring

theorem step_balance {p : Settings} {s : State} {u : Input} {x : Frame}
    (ok : step p s u = some x) :
    x.state.valid p ∧ x.state.total = s.total + u.net ∧
    x.carb.oxidized + x.fat.oxidized = u.demand ∧
    0 ≤ x.carb.oxidized ∧ 0 ≤ x.fat.oxidized := by
  unfold step at ok
  split at ok
  · rename_i h
    dsimp only at ok
    split at ok
    · rename_i pass
      injection ok with eq
      subst x
      have limits := carb_limits h.1 h.2.1 h.2.2
      have ox := oxidation_balance p s u (carbohydrate p s u)
      refine ⟨pass.2, ledger .., ox, limits.1, ?_⟩
      change 0 ≤ (turnover p s u (carbohydrate p s u)).oxidized
      linarith [limits.2.1]
    · contradiction
  · contradiction

private theorem accumulate_balance {p : Settings} {t v : Summary} {u : Input}
    (h : accumulate p t u = some v) :
    v.state.valid p ∧ v.state.total = t.state.total + u.net ∧
    v.carbOx + v.fatOx = t.carbOx + t.fatOx + u.demand := by
  cases hs : step p t.state u with
  | none => simp [accumulate, hs] at h
  | some x =>
    simp [accumulate, hs] at h
    subst v
    obtain ⟨hv, he, ho, _⟩ := step_balance hs
    refine ⟨hv, he, ?_⟩
    dsimp only
    linarith

private theorem trajectory {p : Settings} {t v : Summary} {plan : List Input}
    (ht : t.state.valid p) (h : plan.foldlM (accumulate p) t = some v) :
    v.state.valid p ∧ v.state.total = t.state.total + (plan.map Input.net).sum ∧
    v.carbOx + v.fatOx = t.carbOx + t.fatOx + (plan.map Input.demand).sum := by
  induction plan generalizing t with
  | nil =>
    change some t = some v at h
    obtain rfl := Option.some.inj h
    simp [ht]
  | cons u us ih =>
    cases ha : accumulate p t u with
    | none => simp [List.foldlM_cons, ha] at h
    | some a =>
      obtain ⟨hv, he, ho⟩ := accumulate_balance ha
      have hh := ih hv (by simpa [List.foldlM_cons, ha] using h)
      simpa only [List.map_cons, List.sum_cons, he, ho, add_assoc] using hh

theorem run_balance {p : Settings} {s : State} {plan : List Input} {t : Summary}
    (h : run p s plan = some t) :
    t.state.valid p ∧ t.state.total = s.total + (plan.map Input.net).sum ∧
    t.carbOx + t.fatOx = (plan.map Input.demand).sum := by
  unfold run at h
  split at h
  · rename_i hv
    simpa using trajectory hv.2 h
  · contradiction

/-- A nontrivial steady state: release, storage, oxidation, export and clearance
are active while the state is unchanged. -/
theorem reference_step :
    step standard reference maintenance =
      some ⟨reference, ⟨106,250,25,275,250,0⟩, ⟨25,25,100,30,25,5,25,220,100⟩⟩ := by
  decide +kernel

/-- A reference equilibrium also persists over arbitrarily many steps. -/
theorem reference_steady (n : Nat) :
    (run standard reference (List.replicate n maintenance)).map Summary.state = some reference := by
  have stable (m : Nat) (t : Summary) (ht : t.state = reference) :
      ((List.replicate m maintenance).foldlM (accumulate standard) t).map Summary.state =
        some reference := by
    induction m generalizing t with
    | zero => exact congrArg some ht
    | succ m ih =>
      rw [List.replicate_succ, List.foldlM_cons]
      simp only [accumulate, ht, reference_step, Option.bind_some, pure, Option.bind_eq_bind]
      apply ih
      rfl
  have hv : standard.valid ∧ reference.valid standard := by
    unfold Settings.valid State.valid Feeding.Pools.valid
    decide +kernel
  simp only [run, hv]
  exact stable n _ rfl

end NutriForm.Insulin.Dynamics
