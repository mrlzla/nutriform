module
public import NutriForm.Validation.TrialEffects

/-! Standardize two potential change regressions to an excluded study's
    baseline distribution. The target prediction does not see assignment,
    follow-up measurements or response availability in the excluded study. -/
@[expose] public section
namespace NutriForm.Validation.DietTransport
open TrialEffects
open MealHistory (mean)
open VascularRisk (Vec)

structure Model where
  center : Float
  meanChange : Float
  slope : Float
  effect : Float
  interaction : Float
  lower : Float
  upper : Float
  deriving Inhabited

/-- Fit a common baseline slope on within-arm deviations. Each arm's
    separate slope is pulled toward the common one using ten pooled
    baseline variances. Centering restores each observed arm mean. -/
def calibrate (obs : Sample) : Option Model := do
  let f ← estimate obs
  let a := f.active
  let b := f.control
  let center := pre obs
  let penalty := 10*ss obs/(obs.size-1).toFloat
  let slope := fun (xs : Sample) =>
    if ss xs + penalty > 1e-12 then (cross xs + penalty*f.slope)/(ss xs + penalty)
    else f.slope
  let low := slope a
  let high := slope b
  let effect := post a+low*(center-pre a) - (post b+high*(center-pre b))
  let overlapMin := max (← (a.map Observation.x).min?) (← (b.map Observation.x).min?)
  let overlapMax := min (← (a.map Observation.x).max?) (← (b.map Observation.x).max?)
  let avgChange := ((post a + low*(center-pre a)) + (post b + high*(center-pre b)))/2 - center
  return ⟨center,avgChange,(low+high)/2-1,effect,low-high,overlapMin,overlapMax⟩

/-- Expected change under one assignment, with centered binary treatment. -/
def Model.potential (p : Model) (x : Float) (active : Bool) : Float :=
  p.meanChange + p.slope*(x-p.center) +
    (if active then 0.5 else -0.5)*(p.effect+p.interaction*(x-p.center))

def Model.contrast (p : Model) (x : Float) := p.potential x true - p.potential x false

structure Source where
  study : String
  obs : Sample
  deriving Inhabited

structure Prediction where
  constant : Float
  standardized : Float
  trainSE : Float
  support : Float
  deriving Inhabited

def predict (sources : Array Source) (excluded : String) (baseline : Vec) : Option Prediction := do
  guard (!baseline.isEmpty && baseline.all Float.isFinite && !sources.isEmpty &&
    sources.all (·.study != excluded) &&
    (sources.map Source.study).toList.eraseDups.length == sources.size)
  let mut main := 0.0
  let mut shifted := 0.0
  let mut variance := 0.0
  let mut support := 0.0
  let center := mean baseline
  for s in sources do
    let fit ← calibrate s.obs
    main := main + (← estimate s.obs).adjusted
    shifted := shifted + fit.contrast center
    variance := variance + (← stratifiedVariance s.obs fun v => do
      return (← calibrate v).contrast center)
    support := support + (baseline.countP fun x => x ≥ fit.lower && x ≤ fit.upper).toFloat / baseline.size.toFloat
  let k := sources.size.toFloat
  return ⟨main/k,shifted/k,variance.sqrt/k,support/k⟩

def sourcesFor (rows : Array Row) (e excluded : String) : Array Source :=
  primary.toArray.filterMap fun d =>
    if d.study == excluded then none
    else
      let g := paired d e rows
      if g.isEmpty then none else some ⟨d.study,g⟩

def scoreHeader := "train,test,week,outcome,unit,source_n,baseline_n,scored_n,baseline_overlap,observed_adjusted,observed_se,source_effect,standardized,source_se,zero_error,source_error,standardized_error,gain_vs_zero,gain_vs_source,carry_mae,arm_blind_mae,assigned_mae,assigned_gain,assigned_gain_se"

def report (data : Array Row) : Option (Array String) := do
  let mut out := #[scoreHeader]
  for d in primary do
    for e in ["homa","bcaa"] ++ markers do
      let sources := sourcesFor data e d.study
      if sources.isEmpty then continue
      let baseline := (d.rows data).filterMap fun r => r.measure e false
      if baseline.isEmpty then continue
      let p ← predict sources d.study baseline
      let obs := paired d e data
      let truth := (← estimate obs).adjusted
      let variance ← stratifiedVariance obs fun xs => (estimate xs).map (·.adjusted)
      let names := String.intercalate "+" (sources.map Source.study).toList
      let count := (sources.map fun s => s.obs.size).sum
      let info := s!"{names},{d.study},{d.week},{e},{unit e},{count},{baseline.size},{obs.size},{p.support}"
      let abs0 := truth.abs
      let abs1 := (p.constant-truth).abs
      let abs2 := (p.standardized-truth).abs
      let scores := s!"{truth},{variance.sqrt},{p.constant},{p.standardized},{p.trainSE}"
      let models ← sources.mapM fun source => calibrate source.obs
      let losses := obs.map fun r =>
        let y := r.y-r.x
        let active := mean (models.map fun m => m.potential r.x true)
        let control := mean (models.map fun m => m.potential r.x false)
        let blind := ((active+control)/2-y).abs
        let assigned := ((if r.active then active else control)-y).abs
        (y.abs,blind,assigned,blind-assigned)
      let gains := losses.map (·.2.2.2)
      let mae := s!"{mean (losses.map (·.1))},{mean (losses.map (·.2.1))},{mean (losses.map (·.2.2.1))}"
      let error := s!"{abs0},{abs1},{abs2},{abs0-abs2},{abs1-abs2}"
      out := out.push s!"{info},{scores},{error},{mae},{mean gains},{(se2 gains).sqrt}"
  return out

def run : IO UInt32 := do
  let some rows ← load | return 2
  let some lines := report rows | do
    IO.eprintln "Diet transfer failed. Check baseline coverage and eligible source trials for each endpoint."
    return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.DietTransport
