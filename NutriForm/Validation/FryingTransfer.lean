module
public import NutriForm.Food.Processing
public import NutriForm.Validation.Benchmark

/-! Edible lipid after frying. The TPC assay includes polar compounds other
    than oxidation products. It must not be used to calculate aldehyde dose. -/
@[expose] public section
namespace NutriForm.Validation.FryingTransfer
open Food.Processing Benchmark

structure Sample where
  group : String
  item : String
  bath : Rat
  initial : Rat
  fraction : Rat
  finalLipidPct : Option Rat
  measured : Rat
  deriving Repr

/-- Dobarganes 1993 Table V, after 15 fryings. For raw potato the fryer
    share is approximated by one. No fat percentage is imputed. -/
def calibration : List Sample := [
  ⟨"Dobarganes 1993","sunflower",25.7,0,1,none,25.4⟩,
  ⟨"Dobarganes 1993","high oleic A",19.6,0,1,none,19.9⟩,
  ⟨"Dobarganes 1993","high oleic B",18.2,0,1,none,18.7⟩,
  ⟨"Dobarganes 1993","high oleic C",16.5,0,1,none,16.8⟩,
  ⟨"Dobarganes 1993","olive",18.3,0,1,none,19.0⟩]

/-- Holgado 2024 and Ruiz-Méndez 2021 share investigators and potentially
    initial food samples. Treat both as one validation group throughout. -/
def excluded : List Sample := [
  ⟨"Garrido 1994","sunflower fries",18.7,0,1,none,21.2⟩,
  ⟨"Prepared foods","2024 fries linoleic",15,28.3,0.903,some 22.3,14.8⟩,
  ⟨"Prepared foods","2024 fries high oleic",3.4,28.3,0.923,some 22.8,3.3⟩,
  ⟨"Prepared foods","2024 croquettes linoleic",16.9,7.5,0.437,some 38.3,15.1⟩,
  ⟨"Prepared foods","2024 croquettes high oleic",7.1,7.5,0.386,some 39.1,5.4⟩,
  ⟨"Prepared foods","2024 nuggets linoleic",16.4,2.3,0.591,some 38.5,10.9⟩,
  ⟨"Prepared foods","2024 nuggets high oleic",8.6,2.3,0.583,some 36.3,4.6⟩,
  ⟨"Prepared foods","2021 fries olive pomace",14.5,28.3,0.906,some 23.9,14.2⟩,
  ⟨"Prepared foods","2021 croquettes olive pomace",13.8,8.1,0.490,some 35.9,12.0⟩,
  ⟨"Prepared foods","2021 nuggets olive pomace",13.4,8.6,0.513,some 40.1,10.3⟩]

def fit (samples : List Sample) : Option Rat := do
  guard (samples.all fun s => s.fraction == 1 && s.bath > 0 && s.bath ≤ 100 &&
    s.measured ≥ 0 && s.measured ≤ 100)
  let xx := (samples.map fun s => s.bath^2).sum
  guard (xx > 0)
  return (samples.map fun s => s.bath*s.measured).sum/xx

def transfer (k initial bath share : Rat) : Option Rat := do
  guard (k ≥ 0 && bath ≥ 0 && bath ≤ 100)
  mixedPolarPct initial (k*bath) share

def row (k : Rat) (s : Sample) : Option Row := do
  let pred ← transfer k s.initial s.bath s.fraction
  let mix ← mixedPolarPct s.initial s.bath s.fraction
  return ⟨s.group,s.item,s.measured,s.bath,pred,min mix pred,max mix pred⟩

def suite : Option Suite := do
  let k ← fit calibration
  return ⟨"Edible polar material","TPC in final food lipid","percentage points",
    "Fryer TPC","Calibrated transfer plus mixing",← calibration.mapM (row k),
    ← excluded.mapM (row k),
    "Measured bath and compositional fryer share. Raw potato share assumed one. Bounds include mixing alone. No clinical endpoint."⟩

/-- Boskou et al., Tables 2 and 3. Sunflower oil deep frying, consecutive
    batches, µg/g of oil and µg/g of whole fries. -/
def aldehydes : List (Rat × Rat) :=
  [(16,5),(59,6),(89,11),(103,11),(109,10),(129,10),(127,10),(111,8)]

def apparentSlope : Rat :=
  (aldehydes.map fun (bath,food) => bath*food).sum /
    (aldehydes.map fun (bath,_) => bath*bath).sum

/-- Independent chemical stress check only. Kardemir's reported aggregate
    2,4-decadienal is not confirmed to be the single trans,trans isomer. -/
def chipScenario := apparentSlope*97
def chipReport : Rat := 29

/-- Paired pan-fryer readings from the same paper. This diagnostic is
    explicitly outside the study-disjoint suites. -/
def pan : List (Rat × Rat) :=
  [(71,5),(80,6),(77,7),(52,6),(42,5),(36,3),(28,3),(29,3)]

def panError (predict : Rat → Rat) : Rat :=
  (pan.map fun (x,y) => (predict x - y).abs).sum / pan.length

def meanFood : Rat := (aldehydes.map Prod.snd).sum / aldehydes.length

def panMeanError := panError (fun _ => meanFood)
def panTransferError := panError (fun bath => bath*apparentSlope)

end NutriForm.Validation.FryingTransfer
