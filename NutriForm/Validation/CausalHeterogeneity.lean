module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Validation.TrialEffects

/-! Paired cross-study test of baseline effect modification. The potential
    response models see no outcome or assignment fields in the baseline type. -/
@[expose] public section
namespace NutriForm.Validation.CausalHeterogeneity
open TrialEffects
open MealHistory (mean)
open VascularRisk (Vec)

structure Profile where
  glucose : Float
  insulin : Float
  peptide : Float
  nefa : Float
  fat : Float
  deriving Inhabited

def Profile.homa (p : Profile) := p.glucose*p.insulin/405

def profile (r : Row) : Option Profile := do
  let fields ← ["glucose","insulin","peptide","nefa","fat"].mapM fun e => r.measure e false
  let [g,i,c,f,m] := fields | none
  guard (fields.all (· > 0))
  return ⟨g,i,c,f,m⟩

inductive Features where
  | homa | adipose | pancreatic | joint
  deriving BEq

def Features.label : Features → String
  | .homa => "homa"
  | .adipose => "add_adipose"
  | .pancreatic => "add_peptide"
  | .joint => "add_both"

def features (m : Features) (p : Profile) : Vec := Id.run do
  let mut v := #[1, Float.log (p.homa/2)]
  if m == .adipose || m == .joint then
    v := v ++ #[Float.log (p.nefa*p.insulin/5),(p.fat-20)/15]
  if m == .pancreatic || m == .joint then
    v := v ++ #[Float.log (p.peptide/1.5),Float.log (5*p.peptide/p.insulin)]
  return v

structure Record where
  study : String
  active : Bool
  x : Profile
  outcome : Float
  deriving Inhabited

def complete (rows : Array Row) (d : Design) : Array Record :=
  (d.rows rows).filterMap fun r => do
    return ⟨d.study,r.arm == d.active,← profile r,← r.measure "homa" true⟩

structure Fit where
  whenActive : Vec
  whenControl : Vec
  relative : Bool

def fit (src : Array Record) (held : String) (m : Features) (penalty : Float) (relative : Bool) : Option Fit := do
  let first ← src[0]?
  guard (first.study != held && src.all (·.study == first.study) && penalty > 0)
  let armFit : Bool → Option Vec := fun t => do
    let obs := src.filter (·.active == t)
    guard (obs.size ≥ 4)
    let xs := obs.map fun r =>
      let y := if relative then Float.log (r.outcome/r.x.homa) else r.outcome-r.x.homa
      VascularRisk.Row.mk (features m r.x) y 1
    let b ← VerifiedLinear.fit xs penalty
    if !relative then return b
    -- Mean multiplicative residual in this training arm only.
    let correction := mean (xs.map fun r => Float.exp (r.y-(b.zipWith (· * ·) r.x).sum))
    guard (correction.isFinite && correction > 0)
    return b.modify 0 (· + Float.log correction)
  return ⟨← armFit true,← armFit false,relative⟩

def potential (x : Profile) (m : Features) (f : Fit) (t : Bool) :=
  let b := if t then f.whenActive else f.whenControl
  let y := (b.zipWith (· * ·) (features m x)).sum
  if f.relative then x.homa * Float.exp y else x.homa + y

def report (rows : Array Row) : Option (Array String) := do
  let mut out := #["train,test,train_n,target_baselines,test_n,penalty,scale,model,observed_adjusted,predicted,absolute_effect_error,carry_mae,assigned_mae,gain_vs_homa,paired_se,negative_predictions"]
  let [a,b] := primary.filter (·.heterogeneity) | none
  for (source,target) in [(a,b),(b,a)] do
    let train := complete rows source
    let baseline := (target.rows rows).filterMap profile
    let test := complete rows target
    guard (!baseline.isEmpty && test.size ≥ 2 && train.all (·.study != target.study))
    let truth ← estimate (test.map fun r => ⟨r.active,r.x.homa,r.outcome⟩)
    let carry := mean (test.map fun r => (r.x.homa-r.outcome).abs)
    for relative in [false,true] do
      for penalty in [10.0,3.0,30.0] do
        let ref ← fit train target.study .homa penalty relative
        let old := test.map fun r => (potential r.x .homa ref r.active - r.outcome).abs
        for model in [Features.homa,.adipose,.pancreatic,.joint] do
          let b ← fit train target.study model penalty relative
          let contrast := mean (baseline.map fun x => potential x model b true - potential x model b false)
          let pred := test.map fun r => potential r.x model b r.active
          let errs := pred.zipWith (fun y r => (y-r.outcome).abs) test
          let diff := old.zipWith (· - ·) errs
          let scale := if relative then "log_change" else "absolute_change"
          let key := s!"{source.study},{target.study},{train.size},{baseline.size},{test.size},{penalty},{scale},{model.label}"
          let check := s!"{truth.adjusted},{contrast},{(truth.adjusted-contrast).abs}"
          out := out.push s!"{key},{check},{carry},{mean errs},{mean diff},{(se2 diff).sqrt},{pred.countP (· < 0)}"
  return out

def run : IO UInt32 := do
  let some rows ← load | return 2
  let some lines := report rows | do
    IO.eprintln "Treatment-effect regression failed. Check paired HOMA measurements, study overlap and coefficient bounds."
    return 1
  for line in lines do IO.println line
  return 0
end NutriForm.Validation.CausalHeterogeneity
