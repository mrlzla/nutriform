module
public import NutriForm.Validation.CertifiedLogistic
public import NutriForm.Validation.VascularRisk

@[expose] public section
namespace NutriForm.Validation.IncidentDiabetes

inductive Cohort where
  | nhefs | nlsy79
  deriving BEq, Inhabited

structure Person where
  cohort : Cohort
  fold : Nat
  age : Nat
  male : Nat
  bmi : Float
  /-- Zero means no reported event by the final interview. -/
  diagnosisYearOffset : Nat
  deriving Inhabited

def Person.event (p : Person) (years : Nat) : Bool :=
  p.diagnosisYearOffset > 0 && p.diagnosisYearOffset ≤ years

def Person.sharedAge (p : Person) : Bool := 40 ≤ p.age && p.age ≤ 44

def header := "cohort\tfold\tage\tmale\tbmi_micro\tdiagnosis_year_offset"

def parse (line : String) : Option Person := do
  let [c, f, a, m, b, d] := line.splitOn "\t" | none
  let cohort ← match c with
    | "NHEFS" => some Cohort.nhefs
    | "NLSY79" => some Cohort.nlsy79
    | _ => none
  let fold ← f.toNat?
  let age ← a.toNat?
  let male ← m.toNat?
  let bmiMicro ← b.toNat?
  let bmi := bmiMicro.toFloat / 1000000
  let offset ← d.toNat?
  let ageValid := if cohort == .nhefs then 35 ≤ age && age ≤ 74 else 39 ≤ age && age ≤ 49
  guard (fold < 5 && ageValid && male ≤ 1 && bmi.isFinite && 15 ≤ bmi && bmi ≤ 65 && offset ≤ 25)
  return ⟨cohort, fold, age, male, bmi, offset⟩

inductive Model where
  | constant | demographics | bmi | nonlinearBmi
  deriving Inhabited

def Model.name : Model → String
  | .constant => "Source prevalence"
  | .demographics => "Age + sex"
  | .bmi => "Age + sex + BMI"
  | .nonlinearBmi => "Age + sex + BMI + BMI hinge at 30"

def variables (model : Model) (p : Person) : Array Float :=
  let demographics := #[1, (p.age.toFloat - 42) / 10, p.male.toFloat]
  let bmi := (p.bmi - 25) / 5
  match model with
  | .constant => #[1]
  | .demographics => demographics
  | .bmi => demographics.push bmi
  | .nonlinearBmi => demographics ++ #[bmi, max 0 ((p.bmi - 30) / 5)]

def design (train : Array Person) (years : Nat) (model : Model) : Array VascularRisk.Row :=
  train.map fun p => VascularRisk.Row.mk (variables model p) (if p.event years then 1 else 0) 1

def score (train test : Array Person) (years : Nat) (model : Model) : Option (Array VascularRisk.Score) := do
  let f ← Logistic.fit (design train years model)
  test.mapM fun p => do
    return ⟨← Logistic.predict f (variables model p), p.event years, 1⟩

def crossValidated (data : Array Person) (years : Nat) (model : Model) :
    Option (Array VascularRisk.Score) := do
  let mut out := #[]
  for fold in [:5] do
    let train := data.filter (·.fold != fold)
    let test := data.filter (·.fold == fold)
    guard (!test.isEmpty)
    out := out ++ (← score train test years model)
  return out

def brierLoss (r : VascularRisk.Score) : Float :=
  let residual := r.p - if r.event then 1 else 0
  residual * residual

structure Metrics where
  participants : Nat
  cases : Nat
  observed : Float
  predicted : Float
  brier : Float
  auc : Float
  deriving Inhabited

def summarize (scores : Array VascularRisk.Score) : Option Metrics := do
  guard (!scores.isEmpty && scores.all fun s => s.p.isFinite && 0 ≤ s.p && s.p ≤ 1)
  let n := scores.size.toFloat
  let cases := scores.countP (·.event)
  let roc ← VascularRisk.auc scores
  return ⟨scores.size, cases, cases.toFloat/n, (scores.map (·.p)).sum/n,
    (scores.map brierLoss).sum/n, roc⟩

/-- Independent-person normal approximation for paired Brier differences with fixed predictions. -/
def pairedBrier (base added : Array VascularRisk.Score) : Option (Float × Float) := do
  guard (base.size > 1 && base.size == added.size)
  let pairs := base.zip added
  guard (pairs.all fun (a,b) => a.event == b.event)
  let losses := pairs.map fun (a,b) => brierLoss b - brierLoss a
  let n := losses.size.toFloat
  let average := losses.sum/n
  let se := (losses.foldl (fun s loss => s + (loss-average)*(loss-average)) 0 / ((n-1)*n)).sqrt
  return (average-1.96*se, average+1.96*se)

def table (label : String) (predictions : Model → Option (Array VascularRisk.Score))
    (showPaired : Bool := true) : IO Unit := do
  let models := #[Model.constant, .demographics, .bmi, .nonlinearBmi]
  let predictions ← models.mapM fun model => do
    let some values := predictions model
      | throw <| IO.userError s!"{label}, {model.name}: logistic fit or numerical certificate failed. Check event and nonevent coverage in each training fold."
    return values
  let stats ← predictions.mapIdxM fun i values => do
    let some metrics := summarize values
      | throw <| IO.userError s!"{label}, {models[i]!.name}: cannot score probabilities. Check for cases and noncases in the test set."
    return metrics
  let m := stats[0]!
  IO.println s!"\n{label} | n={m.participants}, cases={m.cases}, observed={100*m.observed}%"
  IO.println "Model | ROC AUC | Mean predicted (%) | Brier x 1000"
  for h : i in [:models.size] do
    let stat := stats[i]!
    IO.println s!"{models[i].name} | {stat.auc} | {100*stat.predicted} | {1000*stat.brier}"
  if showPaired then
    let some (low, high) := pairedBrier predictions[1]! predictions[2]!
      | throw <| IO.userError s!"Paired comparison failed: {label}"
    let delta := 1000.0*(stats[2]!.brier-stats[1]!.brier)
    IO.println s!"BMI minus demographics Brier x 1000: {delta} (95% interval {1000*low}, {1000*high})"

def load (path : String) : IO (Array Person) := do
  let source ← IO.FS.lines path
  unless source[0]? == some header do
    throw <| IO.userError s!"{path}:1: expected TSV header {header}"
  let rows ← (source.extract 1 source.size).mapIdxM fun i line => do
    let some r := parse line | throw <| IO.userError s!"{path}:{i+2}: invalid cohort, fold, age, BMI or diagnosis year"
    return r
  return rows

/-- Run participant-disjoint within-cohort and frozen-model cross-cohort analyses. -/
def report (path : String) : IO Unit := do
  let rows ← load path
  let nhefs := rows.filter (·.cohort == .nhefs)
  let nlsy := rows.filter (·.cohort == .nlsy79)
  let nhefsOverlap := nhefs.filter Person.sharedAge
  let nlsyOverlap := nlsy.filter Person.sharedAge
  unless !nhefsOverlap.isEmpty && !nlsyOverlap.isEmpty do
    throw <| IO.userError "Both cohorts must contain participants aged 40–44"
  IO.println "Incident diabetes or high blood sugar, conditional on observed follow-up"
  for years in #[7, 5] do
    IO.println s!"\nCalendar-year horizon: {years}"
    table "NHEFS age 40–44 → NLSY79 age 40–44" (score nhefsOverlap nlsyOverlap years)
    table "NLSY79 age 40–44 → NHEFS age 40–44" (score nlsyOverlap nhefsOverlap years)
    table "NHEFS age 35–74 → NLSY79 age 40–44" (score nhefs nlsyOverlap years)
    if years == 7 then
      table "NHEFS age 35–74, within-cohort five-fold" (crossValidated nhefs years) false
      table "NLSY79 age 40–44, within-cohort five-fold" (crossValidated nlsyOverlap years) false

end NutriForm.Validation.IncidentDiabetes
