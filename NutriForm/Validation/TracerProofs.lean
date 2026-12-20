module
public import NutriForm.Validation.TracerIR
import Mathlib.Algebra.Order.Ring.Rat
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Validation.TracerIR

private theorem scanGrid_sound (loss : Nat → Rat) (candidates : List Nat)
    (best : Nat × Rat) (hbest : best.2 = loss best.1) :
    let result := scanGrid loss best candidates
    (result.1 = best.1 ∨ result.1 ∈ candidates) ∧ result.2 = loss result.1 ∧
      result.2 ≤ best.2 ∧ ∀ j ∈ candidates, result.2 ≤ loss j := by
  induction candidates generalizing best with
  | nil => simp [scanGrid, hbest]
  | cons j rest ih =>
    simp only [scanGrid]
    split <;> rename_i h
    · obtain ⟨hl, hv, hb, hr⟩ := ih (j, loss j) rfl
      refine ⟨?_, hv, hb.trans h.le, ?_⟩
      · rcases hl with h | h
        · exact Or.inr (List.mem_cons.mpr (Or.inl h))
        · exact Or.inr (List.mem_cons.mpr (Or.inr h))
      · intro i hi
        rcases List.mem_cons.mp hi with rfl | hm
        · exact hb
        · exact hr i hm
    · obtain ⟨hl, hv, hb, hr⟩ := ih best hbest
      refine ⟨?_, hv, hb, ?_⟩
      · exact hl.imp_right fun h => List.mem_cons.mpr (Or.inr h)
      · intro i hi
        rcases List.mem_cons.mp hi with rfl | hm
        · exact hb.trans (le_of_not_gt h)
        · exact hr i hm

theorem winningIndex_sound (loss : Nat → Rat) :
    let best := winningIndex loss
    1 ≤ best ∧ best ≤ 1000 ∧ ∀ j, 1 ≤ j → j ≤ 1000 → loss best ≤ loss j := by
  let grid := List.range' 2 999
  let result := scanGrid loss (1, loss 1) grid
  change 1 ≤ result.1 ∧ result.1 ≤ 1000 ∧
    ∀ j, 1 ≤ j → j ≤ 1000 → loss result.1 ≤ loss j
  have hgrid (j : Nat) : j ∈ grid ↔ 2 ≤ j ∧ j ≤ 1000 := by
    simp only [grid, List.mem_range', Nat.one_mul]
    constructor
    · rintro ⟨i, hi, rfl⟩
      omega
    · intro h
      exact ⟨j - 2, by omega, by omega⟩
  obtain ⟨hl, hv, hb, hr⟩ := scanGrid_sound loss grid (1, loss 1) rfl
  change (result.1 = 1 ∨ result.1 ∈ grid) at hl
  change result.2 = loss result.1 at hv
  change result.2 ≤ loss 1 at hb
  change ∀ j ∈ grid, result.2 ≤ loss j at hr
  have hbounds : 1 ≤ result.1 ∧ result.1 ≤ 1000 := by
    rcases hl with h | hm
    · omega
    · have := (hgrid result.1).mp hm
      omega
  refine ⟨hbounds.1, hbounds.2, fun j hmin hmax => ?_⟩
  rw [← hv]
  by_cases h : j = 1
  · simpa only [h] using hb
  · exact hr j ((hgrid j).mpr ⟨by omega, hmax⟩)

private theorem checked_parameter {k : Rat} {proposal result : Float}
    (h : checkParameter k proposal = some result) :
    ∃ actual, Sensitivity.binary64 result = some actual ∧ (actual - k).abs ≤
      1 / 10000000000 := by
  simp only [checkParameter, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨actual, hactual, _, hguard, rfl⟩ := h
  have hclose : (actual - k).abs ≤ parameterTolerance := by
    by_contra hn
    simp [guard, hn] at hguard
  exact ⟨actual, hactual, hclose⟩

private theorem fit_sources {src : Array Stage} {excluded : String} {rule : Rule}
    {result : Float} (h : fit src excluded rule = some result) :
    (∀ row ∈ src, row.study ≠ excluded) ∧ sourceGroups src ≠ [] ∧
    ∃ groups, decodeGroups (sourceGroups src) = some groups ∧
      fitDecoded (sourceGroups src) groups rule = some result := by
  simp only [fit, bind, Option.bind_eq_some_iff] at h
  obtain ⟨_, hsrc, _, hnonempty, groups, hgroups, hresult⟩ := h
  have hex : (!src.isEmpty && src.all (·.study != excluded)) = true := by
    by_cases hok : (!src.isEmpty && src.all (·.study != excluded)) = true
    · exact hok
    · simp [guard, hok] at hsrc
  have hnonempty' : sourceGroups src ≠ [] := by
    intro hempty
    simp [hempty, guard] at hnonempty
  refine ⟨?_, hnonempty', groups, hgroups, hresult⟩
  simp only [Bool.and_eq_true, Array.all_eq_true, bne_iff_ne] at hex
  intro row hrow
  obtain ⟨i, hi, rfl⟩ := Array.getElem_of_mem hrow
  exact hex.2 i hi

/-- A successful capped-linear or hyperbolic fit excludes the held study and
    returns a binary64 value within the tolerance of an exact grid minimizer. -/
theorem fit_grid_sound {src : Array Stage} {excluded : String} {rule : Rule}
    {result : Float} (h : fit src excluded rule = some result) (hn : rule ≠ .constant) :
    (∀ row ∈ src, row.study ≠ excluded) ∧
    ∃ groups j actual, decodeGroups (sourceGroups src) = some groups ∧
      1 ≤ j ∧ j ≤ 1000 ∧
      (∀ i, 1 ≤ i → i ≤ 1000 →
        studyBalancedMSE groups rule (gridDose j) ≤ studyBalancedMSE groups rule (gridDose i)) ∧
      Sensitivity.binary64 result = some actual ∧ (actual - gridDose j).abs ≤ 1 / 10000000000 := by
  obtain ⟨hex, _, groups, hgroups, hfit⟩ := fit_sources h
  have hgrid : fitGrid groups rule = some result := by
    cases rule with
    | constant => exact (hn rfl).elim
    | linear => exact hfit
    | hyperbolic => exact hfit
  let loss : Nat → Rat := fun j => studyBalancedMSE groups rule (gridDose j)
  let j := winningIndex loss
  have hopt := winningIndex_sound loss
  change checkParameter (gridDose j) (Float.ofNat j / 10) = some result at hgrid
  obtain ⟨actual, hactual, hclose⟩ := checked_parameter hgrid
  exact ⟨hex, groups, j, actual, hgroups, hopt.1, hopt.2.1, hopt.2.2, hactual, hclose⟩

private theorem mapM_properties {α β : Type} (f : α → Option β) (xs : List α)
    (ys : List β) (h : xs.mapM f = some ys) :
    ys.length = xs.length ∧ ∀ y ∈ ys, ∃ x ∈ xs, f x = some y := by
  induction xs generalizing ys with
  | nil =>
    simp only [List.mapM_nil, pure, Option.some.injEq] at h
    subst ys
    simp
  | cons x xs ih =>
    simp only [List.mapM_cons, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
    obtain ⟨y, hy, ys, hys, rfl⟩ := h
    obtain ⟨hlen, hmem⟩ := ih ys hys
    refine ⟨by simp [hlen], fun a ha => ?_⟩
    rcases List.mem_cons.mp ha with rfl | ha
    · exact ⟨x, List.mem_cons_self, hy⟩
    · obtain ⟨z, hz, h⟩ := hmem a ha
      exact ⟨z, List.mem_cons.mpr (Or.inr hz), h⟩

private theorem decoded_nonempty {src : Array Stage} {groups : List (List (Nat × Rat))}
    (hsrc : sourceGroups src ≠ []) (h : decodeGroups (sourceGroups src) = some groups) :
    groups ≠ [] ∧ ∀ group ∈ groups, group ≠ [] := by
  unfold decodeGroups at h
  obtain ⟨hlen, hmem⟩ := mapM_properties _ _ _ h
  refine ⟨fun h => hsrc (List.length_eq_zero_iff.mp (hlen.symm.trans (congrArg List.length h))), ?_⟩
  intro group hgroup hempty
  obtain ⟨raw, hraw, hd⟩ := hmem group hgroup
  have hdlen := (mapM_properties _ _ _ hd).1
  have hrawempty : raw.isEmpty = true := by
    simp only [← Array.isEmpty_toList, List.isEmpty_iff, ← List.length_eq_zero_iff, ← hdlen, hempty,
      List.length_nil]
  obtain ⟨name, _, hh⟩ := List.mem_filterMap.mp hraw
  dsimp only at hh
  split at hh <;> rename_i htest
  · contradiction
  · simp only [Option.some.injEq] at hh
    exact htest (hh ▸ hrawempty)

private def average {α : Type} (rows : List α) (f : α → Rat) : Rat :=
  (rows.map f).sum / (rows.length : Rat)

private def balancedAverage {α : Type} (groups : List (List α)) (f : α → Rat) : Rat :=
  average groups fun group => average group f

private theorem average_affine {α : Type} (rows : List α) (h : rows ≠ [])
    (f g : α → Rat) (a b : Rat) :
    average rows (fun x => f x + a * g x + b) =
      average rows f + a * average rows g + b := by
  have hsum : (rows.map fun x => f x + a * g x + b).sum =
      (rows.map f).sum + a * (rows.map g).sum + (rows.length : Rat) * b := by
    clear h
    induction rows with
    | nil => simp
    | cons x rows ih =>
      simp only [List.map_cons, List.sum_cons, List.length_cons, Nat.cast_add, Nat.cast_one, ih]
      ring
  have hlen : (rows.length : Rat) ≠ 0 := by
    exact_mod_cast fun hlen => h (List.length_eq_zero_iff.mp hlen)
  unfold average
  rw [hsum]
  field_simp

private theorem balancedAverage_affine {α : Type} (groups : List (List α)) (h : groups ≠ [])
    (hgroups : ∀ g ∈ groups, g ≠ []) (f p : α → Rat) (a b : Rat) :
    balancedAverage groups (fun x => f x + a * p x + b) =
      balancedAverage groups f + a * balancedAverage groups p + b := by
  unfold balancedAverage
  rw [← average_affine groups h (fun group => average group f) (fun group => average group p) a b]
  unfold average
  congr 2
  apply List.map_congr_left
  intro group hg
  exact average_affine group (hgroups group hg) f p a b

private theorem studyMean_eq_average {α : Type} (groups : List (List α)) (f : α → Rat) :
    studyMean (groups.map (fun group => group.map f)) = balancedAverage groups f := by
  simp [studyMean, balancedAverage, average, List.map_map, Function.comp_def]

private theorem balancedAverage_congr {α : Type} (groups : List (List α)) {f g : α → Rat}
    (h : ∀ x, f x = g x) : balancedAverage groups f = balancedAverage groups g := by
  rw [funext h]

private theorem constant_optimal (groups : List (List (Nat × Rat))) (h : groups ≠ [])
    (hgroups : ∀ g ∈ groups, g ≠ []) (k : Rat) :
    let center := studyMean (groups.map (List.map Prod.snd))
    studyBalancedMSE groups .constant center ≤ studyBalancedMSE groups .constant k := by
  let c := balancedAverage groups Prod.snd
  have hc : studyMean (groups.map (List.map Prod.snd)) = c :=
    studyMean_eq_average groups Prod.snd
  rw [hc]
  simp only [studyBalancedMSE, Rule.predictExact, studyMean_eq_average]
  have hzero : balancedAverage groups (fun x => c - x.2) = 0 := by
    have hh := balancedAverage_affine groups h hgroups Prod.snd Prod.snd (-2) c
    have hfun (x : Nat × Rat) : x.2 + -2 * x.2 + c = c - x.2 := by ring
    rw [balancedAverage_congr groups hfun] at hh
    change _ = c + -2 * c + c at hh
    calc
      _ = c + -2 * c + c := hh
      _ = 0 := by ring
  have hh := balancedAverage_affine groups h hgroups
    (fun x => (c - x.2) * (c - x.2)) (fun x => c - x.2) (2 * (k - c)) ((k - c) * (k - c))
  have hfun (x : Nat × Rat) :
      (c - x.2) * (c - x.2) + 2 * (k - c) * (c - x.2) + (k - c) * (k - c) =
        (k - x.2) * (k - x.2) := by ring
  rw [balancedAverage_congr groups hfun, hzero, mul_zero, add_zero] at hh
  rw [hh]
  exact le_add_of_nonneg_right (mul_self_nonneg _)

/-- The successful constant fit returns a value within the same tolerance of
    the exact minimizer of the study-balanced squared-error objective. -/
theorem fit_constant_sound {src : Array Stage} {excluded : String} {result : Float}
    (h : fit src excluded .constant = some result) :
    (∀ row ∈ src, row.study ≠ excluded) ∧
    ∃ groups center actual, decodeGroups (sourceGroups src) = some groups ∧
      center = studyMean (groups.map (List.map Prod.snd)) ∧
      (∀ k, studyBalancedMSE groups .constant center ≤ studyBalancedMSE groups .constant k) ∧
      Sensitivity.binary64 result = some actual ∧ (actual - center).abs ≤ 1 / 10000000000 := by
  obtain ⟨hex, hsrc, groups, hgroups, hfit⟩ := fit_sources h
  obtain ⟨hne, hnonempty⟩ := decoded_nonempty hsrc hgroups
  obtain ⟨actual, hactual, hclose⟩ := checked_parameter hfit
  exact ⟨hex, groups, _, actual, hgroups, rfl, constant_optimal groups hne hnonempty, hactual, hclose⟩

end NutriForm.Validation.TracerIR
