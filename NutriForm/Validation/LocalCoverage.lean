module
public import NutriForm.Validation.AdaptiveBands

/-! Exploratory follow-up to cohort-level calibration. A recording-specific
    order statistic is formed before adding each next standardized residual. -/
@[expose] public section
namespace NutriForm.Validation.LocalCoverage
open PersonalTransfer (Panel Target)
open AdaptiveBands (intervalScore cutoff)
open VascularRisk (Vec)

structure Band where
  err : Float
  radius : Float
  deriving Inhabited

def Band.score (b : Band) := intervalScore b.err b.radius
def Band.covered (b : Band) := if b.err ≤ b.radius then 1.0 else 0.0

structure Comparison where
  person : Nat
  history : Nat
  previous : Band
  adaptive : Band
  localRank : Band
  deriving Inhabited

def evaluate (data : Panel) (study : String) (target : Target) : Option (Array Comparison) := do
  let src := data.filter (·.study != study)
  let test := data.filter (·.study == study)
  let (train,cal) ← AdaptiveBands.splitExcluding data study
  let fit ← AdaptiveBands.train target study train cal
  let earlier ← PersonalTransfer.fit src study target
  let legacy ← PersonalTransfer.replay target test earlier.population earlier.offset earlier.rule
  let rs ← AdaptiveBands.residuals target test fit.forecast.model fit.baseline
  guard (rs.size == test.size && legacy.size == test.size)
  let mut histories : Std.HashMap (Nat × Nat) Vec := {}
  let mut rows := #[]
  for i in [:test.size] do
    let meal := test[i]!
    let a := legacy[i]!
    let b := rs[i]!
    let id := (meal.person,meal.session)
    let past := histories.getD id #[]
    guard (meal.person == a.person && a.person == b.person && a.history == b.history &&
      past.size == b.history)
    let q := fit.forecast.adaptiveQuantile
    let r := cutoff q past
    if b.history > 0 then
      let old := PersonalTransfer.personalRadius earlier a.history a.pastError
      rows := rows.push ⟨meal.person,b.history,⟨PersonalTransfer.distance a,old⟩,
        ⟨b.hierarchical,q*b.scale⟩,⟨b.hierarchical,r*b.scale⟩⟩
    histories := histories.insert id (past.push (b.hierarchical/b.scale))
  return rows

def header := "study,target,history,method,people,meals,coverage80,coverage_se,mean_width,interval_score,gain_vs_previous,gain_se"

def report (data : Panel) : Option (Array String) := do
  let mut out := #[header]
  for study in MealHistory.studies do
    for target in [Target.average,.peak] do
      let updated ← evaluate data study target
      for (label,rows) in [("updated",updated),("ten_plus",updated.filter (·.history ≥ 10))] do
        let people := fun f => AdaptiveGlucose.personMeans rows Comparison.person f
        for (method,get) in [("previous",Comparison.previous),("adaptive",Comparison.adaptive),
                             ("personal_rank",Comparison.localRank)] do
          let coverage := people (Band.covered ∘ get)
          guard (coverage.size ≥ 2)
          let width := MealHistory.mean (people fun a => 2*(get a).radius)
          let score := MealHistory.mean (people (Band.score ∘ get))
          let gain := people fun a => a.previous.score - (get a).score
          let labelInfo := s!"{study},{target.label},{label},{method},{coverage.size},{rows.size}"
          let metrics := s!"{MealHistory.mean coverage},{AdaptiveGlucose.pairedSE coverage},{width},{score}"
          out := out.push s!"{labelInfo},{metrics},{MealHistory.mean gain},{AdaptiveGlucose.pairedSE gain}"
  return out

def run : IO UInt32 := do
  let some data ← PersonalTransfer.loadPanel | return 2
  let some lines := report data | do
    IO.eprintln "Local coverage comparison failed. Check person-disjoint calibration and at least two participants in each history window."
    return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.LocalCoverage
