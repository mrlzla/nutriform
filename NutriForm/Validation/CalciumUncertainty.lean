module
public import NutriForm.Validation.CalciumKinetics
public import NutriForm.Validation.Prediction

/-! Train-only parameter sets, model averages and interval calibration.
    The test scan is exposed only to the loss and coverage functions. -/
@[expose] public section
namespace NutriForm.Validation.CalciumUncertainty
open Artery (CT CTfit mean se sq)
open CalciumKinetics (Growth)
open Prediction (Band)

inductive Study where
  | noctx | gong
  deriving BEq, Repr, Inhabited

def Study.label : Study → String
  | .noctx => "NOCTx"
  | .gong => "Gong"

inductive Rule where
  | unchanged | root | prop | refitRoot | refitProp | tuned | near | allPowers | blend
  deriving BEq, Repr, Inhabited

def Rule.label : Rule → String
  | .unchanged => "noChange"
  | .root => "root"
  | .prop => "proportional"
  | .refitRoot => "refitRoot"
  | .refitProp => "refitProp"
  | .tuned => "tuned"
  | .near => "near"
  | .allPowers => "allPowers"
  | .blend => "blend"

def rules : List Rule := [.unchanged,.root,.prop,.refitRoot,.refitProp,.tuned,.near,.allPowers,.blend]

structure Model where
  training : Study
  legacy : CTfit
  profile : Array Growth
  best : Growth
  plausible : Array Growth

def valid (rows : Array CT) : Bool :=
  rows.size > 1 && rows.all fun r => r.start.isFinite && r.finish.isFinite && r.start ≥ 0 && r.finish ≥ 0

def fit (study : Study) (train : Array CT) : Option Model := do
  guard (valid train)
  let legacy ← Artery.fitCT train
  let fits ← CalciumKinetics.profile train
  let best ← CalciumKinetics.bestFit fits
  let near := fits.filter (·.loss ≤ best.loss*1.05)
  guard (!near.isEmpty && fits.size == 21)
  return ⟨study,legacy,fits,best,near⟩

def Model.predict (m : Model) (r : Rule) (t x : Float) : Float :=
  let pred := fun (g : Growth) => CalciumKinetics.forecast g.power g.rate t x
  let root := Insulin.Artery.deposit x m.legacy.mineralVelocity t
  let prop := x * Float.pow m.legacy.proportional t
  match r with
  | .unchanged => x
  | .root => root
  | .prop => prop
  | .refitRoot => pred m.profile[10]!
  | .refitProp => pred m.profile[20]!
  | .tuned => pred m.best
  | .near => mean (m.plausible.map pred)
  | .allPowers => mean (m.profile.map pred)
  | .blend => (root+prop+pred m.best)/3

/-- Range of fitted conditional means. This contains no residual variation. -/
def Model.envelope (m : Model) (t x : Float) : Band :=
  let v := m.plausible.map fun g => CalciumKinetics.forecast g.power g.rate t x
  ⟨v.foldl min v[0]!,v.foldl max v[0]!⟩

/-- Paired percentile bootstrap of external error differences, conditional
    on a frozen fit. Each index corresponds to one participant in one endpoint. -/
def bootstrap (d : Array Float) : Option (Float × Float) := do
  guard (d.size > 1 && d.all Float.isFinite)
  let mut draws := #[]
  let mut state := 83521
  for _ in [:1000] do
    let mut total := 0.0
    for _ in [:d.size] do
      state := state*48271 % 2147483647
      total := total + d[state % d.size]!
    draws := draws.push (total/Float.ofNat d.size)
  let s := draws.qsort (· < ·)
  return (s[24]!,s[974]!)

def pointHeader := "train,test,assay,panel,years,n,rule,mae,rmse,bias,gainVsTuned,gainLo,gainHi,bestPower,plausiblePowers,rangeHit,rangeWidth"

def pointRows (m : Model) (study : Study) (assay panel : String) (years : Float)
    (test : Array CT) : Option (List String) := do
  guard (study != m.training && valid test && years.isFinite && years > 0)
  let residual := fun r => test.map fun a => m.predict r years a.start - a.finish
  let ref := (residual .tuned).map Float.abs
  let band ← Prediction.evaluate90 (test.map fun a => m.envelope years a.start) (test.map (·.finish))
  rules.mapM fun r => do
    let err := residual r
    guard (err.all Float.isFinite)
    let diff := ref.zipWith (· - ·) (err.map Float.abs)
    let (lo,hi) ← bootstrap diff
    return s!"{m.training.label},{study.label},{assay},{panel},{years},{test.size},{r.label}," ++
      s!"{mean (err.map Float.abs)},{(mean (err.map sq)).sqrt},{mean err},{mean diff},{lo},{hi}," ++
      s!"{m.best.power},{m.plausible.size},{band.coverage},{band.width}"

/-- Constant and baseline-scaled symmetric intervals are comparable across
    models. An extra method expands the entire near-fit envelope. -/
inductive Style where
  | constant | scaled | envelope
  deriving BEq, Inhabited

def Style.label : Style → String
  | .constant => "constant"
  | .scaled => "scaled"
  | .envelope => "envelope"

def Style.scale (style : Style) (x : Float) :=
  if style == .constant then 1.0 else (1+x).sqrt

def initialBand (m : Model) (rule : Rule) (style : Style) (x : Float) : Band :=
  if style == .envelope then m.envelope 1 x else
    let y := m.predict rule 1 x
    ⟨y,y⟩

structure Calibrated where
  model : Model
  rule : Rule
  style : Style
  cutoff : Float

def calibrate (m : Model) (rule : Rule) (style : Style) (cal : Array CT) : Option Calibrated := do
  guard (valid cal && (style != .envelope || rule == .near))
  let scores := cal.map fun a =>
    (initialBand m rule style a.start).miss a.finish / style.scale a.start
  return ⟨m,rule,style,← Prediction.cutoff90 scores⟩

def Calibrated.predict (c : Calibrated) (start : Float) : Band :=
  (initialBand c.model c.rule c.style start).expand (c.cutoff*c.style.scale start)

def intervalHeader := "train,test,assay,panel,seed,nFit,nCalibration,nTest,rule,style,cutoff,coverage,below,above,width,intervalScore,mae"

def splitRows (trainId testId : Study) (assay panel : String) (train test : Array CT)
    (seed : Nat) : Option (List String) := do
  guard (trainId != testId && valid train && valid test)
  let (f,c) ← Prediction.partition train.size seed
  let m ← fit trainId (← f.mapM fun i => train[i]?)
  let cal ← c.mapM fun i => train[i]?
  let mut out := []
  for r in rules do
    let mae := mean (test.map fun a => (m.predict r 1 a.start - a.finish).abs)
    for style in [Style.constant,.scaled,.envelope] do
      if style == .envelope && r != .near then continue
      let fitted ← calibrate m r style cal
      let score ← Prediction.evaluate90 (test.map fun a => fitted.predict a.start) (test.map (·.finish))
      out := (s!"{trainId.label},{testId.label},{assay},{panel},{seed},{f.size},{c.size},{test.size}," ++
        s!"{r.label},{style.label},{fitted.cutoff},{score.coverage},{score.below},{score.above}," ++
        s!"{score.width},{score.intervalScore},{mae}") :: out
  return out.reverse

def adaptationHeader := "train,target,assay,seed,nFit,nSourceCalibration,nLocalCalibration,nTest,rule,style,sourceCoverage,localCoverage,sourceWidth,localWidth,sourceScore,localScore,localBelow,localAbove,gain,pairedSE"

/-- Secondary adaptation experiment. Reuse the identical fitted source model
    twice, changing only the cutoff. Evaluate both on the same local test rows.
    The local calibration people are excluded from both scores. -/
def adaptationRows (trainId testId : Study) (assay : String) (train target : Array CT)
    (seed : Nat) : Option (List String) := do
  guard (trainId != testId && valid train && valid target)
  let (f,c) ← Prediction.partition train.size seed
  let (hold,localCal) ← Prediction.partition target.size (seed+10000)
  let m ← fit trainId (← f.mapM fun i => train[i]?)
  let old ← c.mapM fun i => train[i]?
  let fresh ← localCal.mapM fun i => target[i]?
  let test ← hold.mapM fun i => target[i]?
  let y := test.map (·.finish)
  let mut out := []
  for r in rules do
    for style in [Style.constant,.scaled,.envelope] do
      if style == .envelope && r != .near then continue
      let a ← calibrate m r style old
      let b ← calibrate m r style fresh
      let sourceBands := test.map fun row => a.predict row.start
      let localBands := test.map fun row => b.predict row.start
      let src ← Prediction.evaluate90 sourceBands y
      let dst ← Prediction.evaluate90 localBands y
      let diff := (sourceBands.zipWith Band.score90 y).zipWith (· - ·)
        (localBands.zipWith Band.score90 y)
      out := (s!"{trainId.label},{testId.label},{assay},{seed},{f.size},{old.size},{fresh.size},{test.size}," ++
        s!"{r.label},{style.label},{src.coverage},{dst.coverage},{src.width},{dst.width}," ++
        s!"{src.intervalScore},{dst.intervalScore},{dst.below},{dst.above},{mean diff},{se diff}") :: out
  return out.reverse

end NutriForm.Validation.CalciumUncertainty
