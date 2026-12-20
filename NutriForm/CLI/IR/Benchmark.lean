module
public import NutriForm.CLI.IR.Core
public import NutriForm.Validation.Holdout
public import NutriForm.Validation.Beverage

public section
open NutriForm
namespace CLI.IR
open NutriForm.Insulin

namespace Benchmark
open NutriForm.Validation

def stats (label : String) (rows : List Prediction) (f : Prediction → Rat) : IO Unit := do
  let l := losses f rows
  IO.println s!"{label} | n={l.count} | MAE {fmt (l.absolute/l.count)} | mean signed error {fmt (l.signed/l.count)} | MSE {fmt (l.squared/l.count)}"

def table (label : String) (rows : List Prediction) : IO Unit := do
  IO.println s!"\n{label} · liver fat change in percentage points"
  IO.println "Study / arm | observed | fitted | fitted minus observed | original"
  for x in rows do
    let p := x.row.protocol
    let name := match p.trial with
      | .luukkonen => "Luukkonen"
      | .lipogain => "LIPOGAIN"
      | .lipogain2 => "LIPOGAIN-2"
    IO.println s!"{name} / {p.arm} | {fmt x.row.changePP} | {fmt x.fitted} | {fmt (x.fitted-x.row.changePP)} | {fmt x.original}"
  stats "Fitted" rows Prediction.fitted
  stats "Original" rows Prediction.original
  stats "No change" rows (fun _ => 0)

def juiceTest : IO UInt32 := do
  let some l := Beverage.fitLine Beverage.train | do
    IO.eprintln "Cannot fit the Matsuda response to HFCS-55 dose."
    return 1
  IO.println "Matsuda insulin sensitivity index change, higher is more sensitive. Rounded arm means."
  IO.println s!"HFCS-55 training line (PMID 35458210): {l.intercept} + ({l.slope}) × dose in % energy requirement."
  IO.println "All four ingredient models give identical training predictions. Test only: OJ vs sucrose (PMID 33652807)."
  IO.println s!"Observed OJ {fmt Drinks.Pilot.orangeMatsuda}, sucrose {fmt Drinks.Pilot.sucroseMatsuda}, difference {fmt Drinks.Pilot.contrast}, p = {fmt Drinks.Pilot.betweenP}."
  IO.println "Hypothesis | OJ | sucrose | OJ minus sucrose | test MAE"
  for h in Beverage.hypotheses do
    let label := match h with
      | .total => "total carbohydrate"
      | .fructose => "fructose"
      | .glucose => "glucose"
      | .glucoseWithOligos => "glucose + oligosaccharides"
    let o := Beverage.orange l h
    let s := Beverage.sugar l h
    IO.println s!"{label} | {fmt o} | {fmt s} | {fmt (o-s)} | {fmt (Beverage.mae l h)}"
  IO.println "This is an exploratory cross-study comparison. It cannot establish that juice improves insulin sensitivity."
  return 0

def folds : IO UInt32 := do
  let some reports := crossValidate 0 | do
    IO.eprintln "Cannot evaluate one or more liver-fat study holdouts."
    return 1
  IO.println "Secondary study-wise cross-validation. Fit on two studies, evaluate the remaining one."
  for f in reports do
    let p := f.chosen.params
    IO.println s!"Training n={f.chosen.loss.count} arms. SFA={fmt p.satDelivery}, UFA={fmt p.unsatDelivery}, clearance={fmt p.clearance}"
    table "Excluded study" f.predictions
  let pooled := reports.flatMap Fold.predictions
  IO.println "\nAll out-of-fold predictions, weighted equally by arm"
  stats "Fitted" pooled Prediction.fitted
  stats "Original" pooled Prediction.original
  stats "No change" pooled (fun _ => 0)
  return 0

def predictions : IO UInt32 := do
  let some c := fit 0 | do
    IO.eprintln "Cannot calibrate hepatic lipid delivery and clearance on the training arms."
    return 1
  let some ys := forecasts c 0 | do
    IO.eprintln "The fitted liver-fat model could not forecast all evaluation arms."
    return 1
  IO.println "Training-only fit, exact predicted changes in pp (no evaluation outcomes read)"
  for row in evaluation, y in ys do
    IO.println s!"{repr row.trial} {row.arm} | {y}"
  return 0

def profile : IO UInt32 := do
  let some fits := fitGrid 0 | do
    IO.eprintln "No delivery and clearance parameters in the grid reproduced feasible training states."
    return 1
  IO.println "sat_delivery,unsat_delivery,vldl_clearance,train_mae,train_mse"
  for c in fits do
    let p := c.params
    let l := c.loss
    IO.println s!"{p.satDelivery},{p.unsatDelivery},{p.clearance},{l.absolute/l.count},{l.squared/l.count}"
  return 0

def csv : IO UInt32 := do
  let some r := validate 0 | do
    IO.eprintln "Cannot fit and evaluate the liver-fat holdout."
    return 1
  let some secondary := crossValidate 0 | do
    IO.eprintln "Cannot evaluate one or more liver-fat study holdouts."
    return 1
  IO.println "split,study,arm,observed_pp,predicted_pp,error_pp,original_pp"
  for (label,rows) in [("train", r.train), ("test", r.test),
      ("crossval", secondary.flatMap Fold.predictions)] do
    for v in rows do
      let p := v.row.protocol
      let name := match p.trial with
        | .luukkonen => "Luukkonen"
        | .lipogain => "LIPOGAIN"
        | .lipogain2 => "LIPOGAIN-2"
      IO.println s!"{label},{name},{p.arm},{v.row.changePP},{v.fitted},{v.fitted-v.row.changePP},{v.original}"
  return 0

def main (c : Rat) : IO UInt32 := do
  if c < 0 || 1 < c then
    IO.eprintln "Compensation must lie between 0 and 1."
    return 1
  let some r := validate c | do
    IO.eprintln "The liver-fat holdout could not be simulated at this compensation. Check treatment energy exposure and feasible tissue states in the Luukkonen and LIPOGAIN protocols."
    return 1
  let p := r.chosen.params
  IO.println "Retrospective study holdout. Fit on Luukkonen only. Outcomes are group summaries."
  IO.println s!"Extra nonprotein energy offset by expenditure: {fmt (100*c)}%. Uniform 2000 kcal/day background."
  IO.println s!"Grid {r.fits.length} | squared-error ties {(ties r).length} | selected SFA {fmt p.satDelivery}, UFA {fmt p.unsatDelivery}, VLDL clearance {fmt p.clearance}"
  for x in ties r do
    IO.println s!"  tied delivery/clearance {fmt x.params.satDelivery}, {fmt x.params.unsatDelivery}, {fmt x.params.clearance} | identical arm predictions: {equivalent r x c}"
    let some sat := training.head? | do
      IO.eprintln "The saturated-fat training arm required for the VLDL readout is missing."
      return 1
    let some t := Dynamics.run x.params Dynamics.reference
        (Dynamics.days sat.protocol.duration (sat.protocol.input c)) | do
          IO.eprintln "The tied calibration could not simulate the saturated-fat arm for the VLDL readout."
          return 1
    IO.println s!"    Distinguishing readout, final SAT-arm circulating VLDL lipid (model kcal): {fmt t.state.vldl}"
  let close := near r (1/10)
  IO.println s!"Fits with training MAE ≤ selected MAE + 0.10 pp: {close.length}"
  table "Training" r.train
  table "Held out" r.test
  IO.println "MAE and bias in percentage points, MSE in squared points. Arms within studies are related."
  IO.println "MRI/MRS and baseline scaling are approximations. This does not validate insulin sensitivity or personal predictions."
  return 0
end Benchmark

end CLI.IR
