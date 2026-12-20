module
public import NutriForm.Validation.ReplayProofs
import all NutriForm.Validation.AdaptiveBands
import Init.Data.Array.Sort
meta import NutriForm.Validation.AdaptiveGlucose
meta import NutriForm.Validation.PersonalTransfer

/-! Contracts for the deployed prediction path and recording-specific rank. -/
public section
namespace NutriForm.Validation.AdaptiveBands
open VascularRisk (Vec)

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

theorem cutoff_warmup (initial : Float) {past : Vec} (h : past.size < 10) :
    cutoff initial past = initial := by
  simp [cutoff, Nat.not_le.mpr h]

/-- The selected element is an observed score at the requested one-based
    ceiling rank. The rank is in bounds for every eligible history length. -/
theorem cutoff_rank (initial : Float) {past : Vec} (h : 10 ≤ past.size) :
    ∃ i : Fin (past.mergeSort (· ≤ ·)).size,
      5*i.val < 4*(past.size+1) ∧ 4*(past.size+1) ≤ 5*(i.val+1) ∧
      cutoff initial past = (past.mergeSort (· ≤ ·))[i.val] ∧ cutoff initial past ∈ past := by
  have within : cutoffIndex past.size < (past.mergeSort (· ≤ ·)).size := by
    simp [cutoffIndex]
    omega
  have picked : cutoff initial past =
      (past.mergeSort (· ≤ ·))[cutoffIndex past.size] := by simp [cutoff,h]
  refine ⟨⟨cutoffIndex past.size,within⟩, ?_, ?_, picked, ?_⟩
  · simp [cutoffIndex]; omega
  · simp [cutoffIndex]; omega
  · rw [picked]
    exact Array.mem_mergeSort.mp (Array.getElem_mem within)

theorem cutoff_valid (initial : Float) (past : Vec)
    (source : initial.isFinite = true ∧ 0 ≤ initial)
    (scores : ∀ s ∈ past, s.isFinite = true ∧ 0 ≤ s) :
    (cutoff initial past).isFinite = true ∧ 0 ≤ cutoff initial past := by
  by_cases h : past.size < 10
  · simpa [cutoff_warmup initial h] using source
  · obtain ⟨_,_,_,_,observed⟩ := cutoff_rank initial (Nat.le_of_not_gt h)
    exact scores _ observed

theorem validRadius_spec {point radius : Float} (h : validRadius point radius = true) :
    radius.isFinite = true ∧ 0 ≤ radius ∧
    (point-radius).isFinite = true ∧ (point+radius).isFinite = true ∧
    point-radius ≤ point+radius := by
  simp only [validRadius, Bool.and_eq_true, decide_eq_true_eq] at h
  exact ⟨h.1.1.1.1,h.1.1.1.2,h.1.1.2,h.1.2,h.2⟩

private theorem ForecastHistory.add_spec {target source history row after}
    (h : ForecastHistory.add target source history row = some after) :
    row.2.isSome = true ∧ after.scores.size = history.scores.size+1 ∧
    history.profile.state.available ≤ row.1.minute ∧
    after.profile.state.available = row.1.minute+120 := by
  rcases row with ⟨x,y⟩
  simp only [ForecastHistory.add, bind, Option.bind_eq_some_iff, pure, Option.some.injEq] at h
  obtain ⟨y,hy,_,_,p,hp,_,_,state,hs,rfl⟩ := h
  have ready := PersonalGlucose.forecast_ready hp
  have observed := PersonalGlucose.observed_window hs
  rw [ready.2.2.1] at observed
  exact ⟨by simp [hy], by simp, ready.1, observed.1⟩

private theorem ForecastHistory.foldlM_spec {target source : _}
    {rows : List (PersonalGlucose.Input × Option PersonalGlucose.Outcome)}
    {history after : ForecastHistory}
    (h : rows.foldlM (ForecastHistory.add target source) history = some after) :
    after.scores.size = history.scores.size + rows.length ∧
    history.profile.state.available ≤ after.profile.state.available ∧
    ∀ row ∈ rows, row.2.isSome = true ∧ row.1.minute+120 ≤ after.profile.state.available := by
  induction rows generalizing history with
  | nil =>
    simp only [List.foldlM_nil, pure, Option.some.injEq] at h
    subst after
    simp
  | cons row rest ih =>
    simp only [List.foldlM_cons, bind, Option.bind_eq_some_iff] at h
    obtain ⟨mid, step, tail⟩ := h
    have front := ForecastHistory.add_spec step
    have last := ih tail
    refine ⟨?_, ?_, ?_⟩
    · simp only [last.1, front.2.1, List.length_cons]; omega
    · omega
    · simp only [List.mem_cons]
      rintro r (rfl | member)
      · exact ⟨front.1, front.2.2.2 ▸ last.2.1⟩
      · exact last.2.2 r member

private theorem ForecastHistory.finish_spec {m history next result}
    (h : ForecastHistory.finish m history next = some result) :
    history.profile.state.available ≤ next.minute ∧
    result.point.isFinite = true ∧ result.population.isFinite = true ∧
    0 < result.radius ∧ validRadius result.point result.radius = true ∧
    result.pastRadius.isSome = decide (10 ≤ history.scores.size) ∧
    ∀ w, result.pastRadius = some w → validRadius result.point w = true := by
  simp only [ForecastHistory.finish, bind, Option.bind_eq_some_iff, pure] at h
  obtain ⟨p,hp,_,hr,tail⟩ := h
  have ready := PersonalGlucose.forecast_ready hp
  have radius := guard_ok hr
  simp only [Bool.and_eq_true, decide_eq_true_eq] at radius
  by_cases eligible : 10 ≤ history.scores.size
  · simp only [ge_iff_le, eligible, ite_true, Option.bind_some, Option.bind_eq_some_iff,
      Option.some.injEq] at tail
    obtain ⟨_,checked,rfl⟩ := tail
    refine ⟨ready.1, ready.2.2.2.1, ready.2.2.2.2, radius.1.2, radius.2, by simp [eligible], ?_⟩
    intro w hw
    cases hw
    exact guard_ok checked
  · simp only [ge_iff_le, eligible, ite_false, Option.bind_some, Option.some.injEq] at tail
    subst result
    exact ⟨ready.1, ready.2.2.2.1, ready.2.2.2.2, radius.1.2, radius.2, by simp [eligible],
      by simp⟩

/-- Every outcome used by an accepted prediction has a response window that
    closed by the start of the pending meal.
    The exploratory band starts with the tenth completed outcome. Every band
    returned by the execution path passes the finite endpoint and order check. -/
theorem predict_spec {target model rows result}
    (h : predict target model rows = some result) :
    ∃ next, rows.back? = some (next, none) ∧
      (∀ row ∈ rows.pop, row.2.isSome = true ∧ row.1.minute+120 ≤ next.minute) ∧
      result.point.isFinite = true ∧ result.population.isFinite = true ∧
      0 < result.radius ∧ validRadius result.point result.radius = true ∧
      result.pastRadius.isSome = decide (10 ≤ rows.pop.size) ∧
      ∀ w, result.pastRadius = some w → validRadius result.point w = true := by
  simp only [predict, bind, Option.bind_eq_some_iff] at h
  obtain ⟨⟨next,pending⟩,hn,_,hg,profile,_,history,hh,hf⟩ := h
  have missing := guard_ok hg
  simp only [Bool.and_eq_true] at missing
  have noOutcome := missing.1.1
  cases pending with
  | some _ => simp at noOutcome
  | none =>
    have folded := ForecastHistory.foldlM_spec (by rwa [Array.foldlM_toList] :
      rows.pop.toList.foldlM (ForecastHistory.add target model.model.sourceLoss)
        {profile} = some history)
    have finished := ForecastHistory.finish_spec hf
    refine ⟨next,hn,?_,finished.2.1,finished.2.2.1,finished.2.2.2.1,
      finished.2.2.2.2.1,?_,finished.2.2.2.2.2.2⟩
    · intro row member
      have learned := folded.2.2 row (Array.mem_toList_iff.mpr member)
      exact ⟨learned.1, Nat.le_trans learned.2 finished.1⟩
    · simpa [folded.1] using finished.2.2.2.2.2.1

private def testMeal (minute : Nat) : PersonalGlucose.Input :=
  ⟨minute,120,0,50,0,none,none,none⟩

private def testModel (intercept : Float := 10) : Calibrated :=
  ⟨⟨#[intercept,0,0,0],⟨2,5,4⟩,1⟩,1,1⟩

private def testRows (n : Nat) : Array (PersonalGlucose.Input × Option PersonalGlucose.Outcome) :=
  ((Array.range n).map fun i => (testMeal (120*i),some ⟨12,15⟩)).push
    (testMeal (120*n),none)

#guard cutoff 20 #[2,5,6,9,10,8,7,3,4,9,1] == 9
#guard (predict .average testModel (testRows 9)).any (·.pastRadius.isNone)
#guard (predict .average testModel (testRows 10)).any (·.pastRadius.isSome)
#guard (predict .average testModel #[(testMeal 0,some ⟨-121,15⟩),(testMeal 120,none)]).isNone
#guard (predict .average testModel #[(testMeal 0,some ⟨12,15⟩),(testMeal 119,none)]).isNone
#guard (predict .average testModel #[(testMeal 0,none),(testMeal 120,none)]).isNone

-- Both the point and exploratory radius are finite, but their sum overflows.
#guard (do
  let m := testModel 1.2e308
  let profile ← AdaptiveGlucose.Profile.start m.model
  let history : ForecastHistory := ⟨profile,0,Array.replicate 10 1.0e308⟩
  let point ← profile.next (testMeal 0)
  let scale := forecastScale m.model.sourceLoss (AdaptiveGlucose.leverage point) 0 0
  let radius := cutoff m.adaptiveQuantile history.scores * scale
  return point.estimate.isFinite && radius.isFinite && !(point.estimate+radius).isFinite &&
    (history.finish m (testMeal 0)).isNone) == some true

end NutriForm.Validation.AdaptiveBands
