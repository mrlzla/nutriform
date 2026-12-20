module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Validation.Suppression

/-! Estimate steady-state plasma glucose against an independent protocol.
    The input representation deliberately has no suppression-test outcome. -/
@[expose] public section
namespace NutriForm.Validation.SuppressionTransfer
open Insulin.OralRecovery Suppression
open VascularRisk (Vec Row)
open MealHistory (mean)

structure Inputs where
  glucose : Curve
  homa : Option Float
  recovery : Float
  deriving Inhabited

def inputs (r : Subject) (clinical : Bool) (q : Float) : Option Inputs := do
  let f ← identify r.glucose q
  return ⟨r.glucose,if clinical then r.clinical else r.homa,f.recovery⟩

inductive Model where
  | constant | fasting | area | shape | recovery | homa | joint | kinetic
  deriving Inhabited, BEq

def Model.label : Model → String
  | .constant => "source_mean"
  | .fasting => "fasting_glucose"
  | .area => "glucose_auc"
  | .shape => "three_glucose"
  | .recovery => "glucose_recovery"
  | .homa => "homa"
  | .joint => "homa_auc"
  | .kinetic => "homa_recovery"

def Model.features (m : Model) (r : Inputs) : Option Vec := do
  let g := r.glucose
  let b := (g.fasting - 100)/20
  let a := (g.mean - 120)/40
  let k := r.recovery/0.025
  match m with
  | .constant => return #[1]
  | .fasting => return #[1,b]
  | .area => return #[1,b,a]
  | .shape => return #[1,b,a,(g.halfHour-g.twoHours)/40]
  | .recovery => return #[1,b,a,k]
  | .homa => return #[1,Float.log (← r.homa)]
  | .joint => return #[1,Float.log (← r.homa),b,a]
  | .kinetic => return #[1,Float.log (← r.homa),b,a,k]

structure Case where
  study : Study
  x : Inputs
  y : Float
  deriving Inhabited

def regress (train : Array Case) (excluded : Study) (m : Model) : Option Vec := do
  guard (train.size ≥ 6 && train.all (·.study != excluded))
  let rows ← train.mapM fun r => do
    let x ← m.features r.x
    guard (x.all Float.isFinite && r.y.isFinite && r.y > 0)
    return Row.mk x r.y 1
  VerifiedLinear.fit rows 0.000001

def predict (m : Model) (coef : Vec) (r : Inputs) : Option Float := do
  let x ← m.features r
  guard (x.size == coef.size)
  let y := (coef.zipWith (· * ·) x).sum
  guard y.isFinite
  return y

structure Estimate where
  coef : Vec
  se : Vec
  radius : Float
  deriving Inhabited

/-- Each deletion omits the entire source person. The radius is descriptive
    and calibrated from out-of-fold errors in the training study alone. -/
def estimate (train : Array Case) (held : Study) (m : Model) : Option Estimate := do
  let coef ← regress train held m
  let mut errors := #[]
  let mut fits := #[]
  for i in [:train.size] do
    let b ← regress (train.eraseIdx! i) held m
    fits := fits.push b
    errors := errors.push ((← predict m b train[i]!.x) - train[i]!.y).abs
  let n := Float.ofNat train.size
  let mut se : Vec := #[]
  for j in [:coef.size] do
    let center := mean (fits.map fun b => b[j]!)
    let var := (fits.map fun b => (b[j]!-center)*(b[j]!-center)).sum * ((n-1)/n)
    se := se.push var.sqrt
  let radius := (errors.qsort (· < ·))[(4*train.size+4)/5-1]!
  guard (radius.isFinite && radius > 0 && se.all Float.isFinite)
  return ⟨coef,se,radius⟩

abbrev seMean := NutriForm.Statistics.seMean

def header := "sample,train,test,train_n,test_n,appearance_per_min,model,reference,mae,rmse,bias,pair_gain,gain_se,coverage80,width80,interval_score,infusion_scaled_mae,intercept,intercept_se,b1,b1_se,b2,b2_se,b3,b3_se,b4,b4_se"

def score (name : String) (train test : Array Case) (held : Study) (q : Float)
    (m base : Model) : Option String := do
  guard (test.size ≥ 2 && test.all (·.study == held))
  let f ← estimate train held m
  let b ← regress train held base
  let source := train[0]!.study
  let forecasts ← test.mapM fun r => predict m f.coef r.x
  let refs ← test.mapM fun r => predict base b r.x
  let err := forecasts.zipWith (fun a r => a-r.y) test
  let absErr := err.map Float.abs
  let paired := (refs.zipWith (fun a r => (a-r.y).abs) test).zipWith (· - ·) absErr
  let rmse := (mean (err.map fun e => e*e)).sqrt
  let covered := mean (absErr.map fun e => if e ≤ f.radius then 1 else 0)
  let width := 2*f.radius
  let cost := mean (absErr.map fun e => width + 10*max 0 (e-f.radius))
  let adjusted := mean (forecasts.zipWith (fun a r => (a*held.infusion/source.infusion-r.y).abs) test)
  let mut cells := #[name,source.label,held.label,toString train.size,toString test.size,toString q,m.label,base.label]
  cells := cells ++ #[mean absErr,rmse,mean err,mean paired,seMean paired,covered,width,cost,adjusted].map toString
  for i in [:5] do
    cells := cells.push ((f.coef[i]?.map toString).getD "")
    cells := cells.push ((f.se[i]?.map toString).getD "")
  return String.intercalate "," cells.toList

def glucoseModels : List (Model × Model) :=
  [(.constant,.constant),(.fasting,.constant),(.area,.fasting),(.shape,.area),(.recovery,.area)]

def allModels := glucoseModels ++ [(.homa,.area),(.joint,.homa),(.kinetic,.joint)]

def report (data : Array Subject) : Option (Array String) := do
  let mut out := #[header]
  for name in ["glucose","paired","clinical","nearby"] do
    let clinical := name == "clinical"
    let eligible := data.filter fun p =>
      match name with
      | "glucose" => true
      | "clinical" => p.clinical.isSome
      | "nearby" => p.homa.isSome && (p.study != .hall || p.gap.any (· ≤ 180))
      | _ => p.homa.isSome
    for q in [0.025,0.010,0.050] do
      if q != 0.025 && (clinical || name == "nearby") then continue
      let cases ← eligible.mapM fun p => do
        return Case.mk p.study (← inputs p clinical q) p.sspg
      for held in [Study.hall,Study.metwally] do
        let train := cases.filter (·.study != held)
        let test := cases.filter (·.study == held)
        for (m,base) in (if name == "glucose" then glucoseModels else allModels) do
          if q != 0.025 && m != .recovery && m != .kinetic then continue
          out := out.push (← score name train test held q m base)
  return out

def run : IO UInt32 := do
  let some rows ← load | return 2
  let some results := report rows | do
    IO.eprintln "Suppression transfer failed. Check paired visits, training coverage and leave-one-out fits."
    return 1
  for r in results do IO.println r
  return 0

end NutriForm.Validation.SuppressionTransfer
