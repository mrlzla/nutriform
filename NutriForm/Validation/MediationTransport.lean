module
public import NutriForm.Validation.SequentialMediation

/-! Whole-study replay of candidate intermediate pathways.
    Predict first with baseline and assignment, then with the observed
    intermediate. Only shared lower-carbohydrate contrasts enter. -/
@[expose] public section
namespace NutriForm.Validation.MediationTransport
open SequentialMediation
open MealHistory (mean)
open VascularRisk (Vec)

def primary (k : Path) : Bool :=
  k.contrast == "lower_carb" &&
  (k.study != "Bath" || k.early == 7 ||
   (k.marker == "weight" && k.endpoint == "leptin") ||
   ["cgm_mean","cgm_cv"].contains k.marker)

def compatible (a b : Path) : Bool :=
  primary a && primary b && a.study != b.study && a.marker == b.marker &&
  a.endpoint == b.endpoint

structure Predictions where
  before : Float
  updated : Float
  earlyN : Nat
  observedA : Float
  fits : Array Fit

/-- The excluded study supplies pre-outcome data. Its early assignment slope
    uses all eligible intermediate visits even if the outcome is unavailable. -/
def calibrate (sources : Array Group) (key : Path) (early : Array Early) :
    Option Predictions := do
  guard (!sources.isEmpty && sources.all (fun s => compatible key s.key) &&
    (sources.map (·.key.study)).toList.eraseDups.length == sources.size)
  guard (early.countP (·.active) ≥ 3 && early.countP (!·.active) ≥ 3 &&
    (early.map Early.id).toList.eraseDups.length == early.size)
  let a ← ols (early.map fun p => design p.x p.active) (early.map Early.m)
  let fits ← sources.mapM fun g => fit g.rows
  return ⟨mean (fits.map Fit.total), mean (fits.map fun f => f.direct + a[1]!*f.beta),
          early.size, a[1]!,fits⟩

abbrev se := NutriForm.Statistics.seMean

def header := "test,contrast,day_m,day_y,mediator,outcome,train,train_n,early_n,test_n,source_a,target_early_a,observed_total,baseline_total,updated_total,zero_error,baseline_error,updated_error,carry_mae,baseline_mae,updated_mae,mae_gain,paired_se,people_better"

def score (sources : Array Group) (target : Group) : Option String := do
  let p ← calibrate sources target.key target.intermediates
  let losses ← target.rows.mapM fun r => do
    let before ← p.fits.mapM fun f => f.forecast r.x r.active none
    let updated ← p.fits.mapM fun f => f.forecast r.x r.active (some r.m)
    return ((mean before-r.change).abs,(mean updated-r.change).abs)
  let base := losses.map Prod.fst
  let next := losses.map Prod.snd
  let gains := base.zipWith (· - ·) next
  let measured := (← fit target.rows).total
  let prior := mean (target.rows.map fun r => r.change.abs)
  let names := String.intercalate "+" (sources.map (·.key.study)).toList
  let n := (sources.map (·.rows.size)).sum
  let info := s!"{target.key.label},{names},{n},{p.earlyN},{target.rows.size}"
  let est := s!"{mean (p.fits.map Fit.a)},{p.observedA},{measured},{p.before},{p.updated}"
  let err := s!"{measured.abs},{(p.before-measured).abs},{(p.updated-measured).abs}"
  return s!"{info},{est},{err},{prior},{mean base},{mean next},{mean gains},{se gains},{gains.countP (· > 0)}"

def report (gs : Array Group) : Except String (Array String) := do
  let mut out := #[header]
  for target in gs do
    let sources := gs.filter fun g => compatible target.key g.key
    if sources.isEmpty then continue
    let some row := score sources target | throw s!"{target.key.label}: held-out calibration, prediction or scoring failed"
    out := out.push row
  return out

def run : IO UInt32 := do
  let some data ← load | return 2
  match report data with
  | .error message => IO.eprintln message; return 1
  | .ok lines =>
    for line in lines do IO.println line
    return 0
end NutriForm.Validation.MediationTransport
