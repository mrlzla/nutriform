module
public import Std

/-! Mechanisms with separate units. Texture and eating pace act on intake,
    short-interval compensation on the next course, and assayed concentrations
    on ingested quantities. No automatic effect of a processing label. -/
@[expose] public section
namespace NutriForm.Food.Processing

inductive Texture where
  | harder | unchanged | softer
  deriving Repr, DecidableEq

/-- Calibrated hard/soft eating rate from Bolhuis et al., lunch, g/min. -/
def rateRatio : Texture → Rat
  | .harder => 25/37
  | .unchanged => 1
  | .softer => 37/25

def pace (gramsPerMinute : Rat) (texture : Texture) : Option Rat := do
  guard (gramsPerMinute > 0)
  return gramsPerMinute * rateRatio texture

def density (grams kcal : Rat) : Option Rat := do
  guard (grams > 0 && kcal ≥ 0)
  return kcal/grams

def toFloat (x : Rat) : Float := Float.ofInt x.num / Float.ofNat x.den

structure Elasticities where
  rate : Float
  density : Float
  deriving Repr

/-- Four assigned-rate × offered-density cell means. Marginal slopes of log
    intake on the log inputs. No dependence on measured meal duration. -/
def factorial (slowRate fastRate lowED highED slowLow slowHigh fastLow fastHigh : Float) :
    Option Elasticities := do
  guard ([slowRate,fastRate,lowED,highED,slowLow,slowHigh,fastLow,fastHigh].all
    fun x => x.isFinite && x > 0)
  guard (slowRate < fastRate && lowED < highED)
  let r := ((fastLow/slowLow).log + (fastHigh/slowHigh).log)/(2*(fastRate/slowRate).log)
  let d := ((slowHigh/slowLow).log + (fastHigh/fastLow).log)/(2*(highED/lowED).log)
  guard (r.isFinite && d.isFinite)
  return ⟨r,d⟩

/-- Karl et al., Table 2. Assigned rate g/min, density kcal/g, intake kcal. -/
def calibration := factorial 20 80 1.2 1.6 601 733 697 999

def intakeRatio (b : Elasticities) (paceRatio edRatio : Rat) : Option Float := do
  guard (paceRatio > 0 && edRatio > 0)
  let y := Float.pow (toFloat paceRatio) b.rate * Float.pow (toFloat edRatio) b.density
  guard (y.isFinite && y > 0)
  return y

/-- A controlled portion with measured nutritional and ingredient contents.
    Each additive has its own mass. Missing concentration stays unknown. -/
inductive Agent where
  | carrageenan | celluloseGum | polysorbate80 | soyLecithin
  deriving Repr, DecidableEq

structure Ingredient where
  agent : Agent
  mgPerKg : Option Rat
  grams : Rat
  deriving Repr, DecidableEq

def dose (agent : Agent) (items : List Ingredient) : Option Rat := do
  let selected := items.filter (·.agent == agent)
  guard (!selected.isEmpty)
  let amounts ← selected.mapM fun i => do
    guard (i.grams ≥ 0)
    if i.grams == 0 then return 0
    let concentration ← i.mgPerKg
    guard (concentration ≥ 0 && concentration ≤ 1000000)
    return concentration*i.grams/1000
  return amounts.sum

/-- Concentrations in µg per g of FINISHED FOOD. Milligrams ingested. -/
def aldehydeMg (grams microgramsPerGram : Rat) : Option Rat := do
  guard (grams ≥ 0 && microgramsPerGram ≥ 0)
  return grams*microgramsPerGram/1000

/-- Conditional mixing of polar compounds in the final food lipid.
    The carried-over component comes from lipid already in the food.
    The fryer fraction must be supplied, not inferred from the endpoint. -/
def mixedPolarPct (original bath fraction : Rat) : Option Rat := do
  guard (fraction ≥ 0 && fraction ≤ 1 && [original,bath].all fun x => x ≥ 0 && x ≤ 100)
  return (1-fraction)*original + fraction*bath

def polarGrams (grams fatPct polarPct : Rat) : Option Rat := do
  guard (grams ≥ 0 && [fatPct,polarPct].all fun x => x ≥ 0 && x ≤ 100)
  return grams*fatPct*polarPct/10000

/-- A satiety readout is the displacement of food energy at the following
    course. Positive displacement can exceed preload energy, but never the
    entire reference course. No inference to long-run compensation. -/
structure Course where
  preloadGrams : Rat
  preloadKcal : Rat
  referenceKcal : Rat
  deriving Repr

structure Displacement where
  perGram : Rat
  perKcal : Rat
  deriving Repr

def courseIntake (x : Course) (d : Displacement) : Option Rat := do
  guard (x.preloadGrams ≥ 0 && x.preloadKcal ≥ 0 && x.referenceKcal ≥ 0 &&
    (x.preloadGrams > 0 || x.preloadKcal == 0) && d.perGram ≥ 0 && d.perKcal ≥ 0)
  return max 0 (x.referenceKcal - (d.perGram*x.preloadGrams+d.perKcal*x.preloadKcal))

end NutriForm.Food.Processing
