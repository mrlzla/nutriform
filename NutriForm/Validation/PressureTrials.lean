module
public import Std

@[expose] public section
namespace NutriForm.Validation.PressureTrials

/-- Arm-level means at one year (mmHg) and trial-specific primary outcome HR.
    These trials compared systolic targets below 120 vs below 140 mmHg. -/
structure Trial where
  name : String
  intensive : Float
  standard : Float
  hr : Float

def sprint : Trial := ⟨"SPRINT",121.4,136.2,0.75⟩ -- PMID 26551272
def accord : Trial := ⟨"ACCORD-BP",119.3,133.5,0.88⟩ -- PMID 20228401
def bproad : Trial := ⟨"BPROAD",121.6,133.2,0.79⟩ -- PMID 39555827

def Trial.gap (t : Trial) := t.standard - t.intensive

/-- Fit log(HR) through the origin to achieved gaps across the training trials.
    Only the gap is supplied for the test trial. -/
def predict (train : List Trial) (gap : Float) : Option Float := do
  guard (!train.isEmpty && train.all fun t => t.hr > 0 && t.gap > 0)
  let xy := (train.map fun t => t.gap * Float.log t.hr).sum
  let xx := (train.map fun t => t.gap * t.gap).sum
  let hr := Float.exp (gap * xy / xx)
  guard (hr.isFinite && hr > 0)
  return hr

def results : Option (List String) := do
  let mut lines := ["Test trial | observed HR | constant training HR | gap-scaled HR"]
  for (train,test) in [([sprint],[accord,bproad]),([sprint,accord],[bproad])] do
    let mut baseline := 0.0
    let mut model := 0.0
    let n := Float.ofNat test.length
    let constant := (train.map Trial.hr).sum / Float.ofNat train.length
    lines := lines ++ ["Fit on " ++ String.intercalate " + " (train.map Trial.name)]
    for t in test do
      guard (train.all fun x => x.name != t.name)
      let pred ← predict train t.gap
      baseline := baseline + (constant - t.hr).abs/n
      model := model + (pred - t.hr).abs/n
      lines := lines ++ [s!"{t.name} | {t.hr} | {constant} | {pred}"]
    lines := lines ++ [s!"Mean absolute error in HR units | constant {baseline} | gap-scaled {model}"]
  return lines ++ ["Different trial composites. BPROAD is reused in the chronological sensitivity check.",
    "This comparison cannot estimate an ApoB interaction or individual benefit."]

end NutriForm.Validation.PressureTrials
