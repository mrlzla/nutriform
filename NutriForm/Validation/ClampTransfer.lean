module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Statistics
public import NutriForm.Paths
public import Mathlib.Data.List.Defs

public import NutriForm.Validation.ProcessingCohort

/-! Whole-study holdouts for measured glucose infusion rates. Fasting glucose,
fasting insulin, and their product are surrogate predictors. Late clamp measures
are available for protocol diagnostics only. -/
@[expose] public section
namespace NutriForm.Validation.ClampTransfer

inductive Study where
  | ohashi | nicolaisen
  deriving BEq, Inhabited

def Study.label : Study → String
  | .ohashi => "Ohashi2015"
  | .nicolaisen => "Nicolaisen2025"

structure Record where
  study : Study
  group : Nat
  glucose : Float
  insulin : Float
  gir : Float
  lateGlucose : Float
  lateInsulin : Float
  modelOutlier : Bool
  deriving Inhabited

def header := "study\tprotocol_group\tfasting_glucose_mg_dl_micro\tfasting_insulin_uu_ml_micro\t" ++
  "gir_mg_kg_min_micro\tlate_glucose_mg_dl_micro\tlate_insulin_uu_ml_micro\tpublished_model_outlier"

def parse (line : String) : Option Record := do
  let [s, b, g, i, m, cg, ci, o] := line.splitOn "\t" | none
  let study ← #[Study.ohashi, .nicolaisen].find? (·.label == s)
  let group ← b.toNat?
  let parsePositive := fun (value : String) => do
    let n ← value.toNat?
    guard (0 < n && n < 1000000000)
    return n.toFloat / 1000000
  let outlier ← o.toNat?
  guard (if study == .ohashi then group == 0 && outlier ≤ 1
    else (group == 2 || group == 3) && outlier == 0)
  return ⟨study, group, ← parsePositive g, ← parsePositive i, ← parsePositive m,
    ← parsePositive cg, ← parsePositive ci, outlier == 1⟩

inductive Model where
  | constant | glucose | insulin | homa | separate
  deriving Inhabited

def Model.label : Model → String
  | .constant => "source_mean"
  | .glucose => "fasting_glucose"
  | .insulin => "fasting_insulin"
  | .homa => "HOMA_IR"
  | .separate => "separate_glucose_insulin"

def Model.features (m : Model) (r : Record) : Array Float :=
  let g := (r.glucose / 90).log
  let i := (r.insulin / 5).log
  match m with
  | .constant => #[1]
  | .glucose => #[1, g]
  | .insulin => #[1, i]
  | .homa => #[1, g + i]
  | .separate => #[1, g, i]

abbrev mean := NutriForm.Statistics.mean

/-- A fixed ridge of 0.01 penalizes slopes on the log scale. Every fitted quantity
uses source rows only. The constant model is the unpenalized source mean. -/
def predict (m : Model) (source target : Array Record) : Option (Array Float) := do
  let heldOut ← target[0]?
  guard (!source.isEmpty && source.all (·.study != heldOut.study) && target.all (·.study == heldOut.study))
  let beta ← VerifiedLinear.fit (source.map fun r => ⟨m.features r, r.gir, 1⟩) 0.01
  target.mapM fun r => do
    let prediction := (beta.zipWith (· * ·) (m.features r)).sum
    guard prediction.isFinite
    return prediction

/-- Centered midranks. Counting smaller values and ties avoids unstable tie ordering. -/
def ranks (xs : Array Float) : Array Float :=
  xs.map fun x => (xs.countP (· < x)).toFloat + ((xs.countP (· == x)).toFloat - xs.size.toFloat) / 2

def dot (xs ys : Array Float) : Float := (xs.zipWith (· * ·) ys).sum

def spearman (xs ys : Array Float) : Option Float := do
  let x := ranks xs
  let y := ranks ys
  let norm := (dot x x * dot y y).sqrt
  guard (xs.size == ys.size && norm > 0)
  return dot x y / norm

def mae (xs ys : Array Float) : Float := mean (xs.zipWith (fun x y => (x - y).abs) ys)

def rmse (xs ys : Array Float) : Float := (mean (xs.zipWith (fun x y => (x - y) * (x - y)) ys)).sqrt

def isCopenhagen (rs : Array Record) : Bool := rs.all (·.study == .nicolaisen)

def byGroup (rs : Array Record) (xs : Array Float) (group : Nat) : Array Float :=
  ((rs.zip xs).filter (fun (r, _) => r.group == group)).map Prod.snd

/-- Pair the fixed held-out predictions with all possible label allocations within
each Copenhagen protocol group. Report the full range of achievable MAE and the
upper-tail fraction of rank correlations as large as the positional pairing. -/
def linkage (rs : Array Record) (pred obs : Array Float) : Float × Float × Float := Id.run do
  let groups := #[2, 3]
  let rPred := ranks pred
  let rObs := ranks obs
  let observed := dot rPred rObs
  let mut minLoss := 0.0
  let mut maxLoss := 0.0
  let mut contributions := #[]
  for group in groups do
    let p := (byGroup rs pred group).qsort (· ≤ ·)
    let y := (byGroup rs obs group).qsort (· ≤ ·)
    minLoss := minLoss + mae p y * p.size.toFloat
    maxLoss := maxLoss + mae p y.reverse * p.size.toFloat
    let a := byGroup rs rPred group
    let b := byGroup rs rObs group
    contributions := contributions.push (b.toList.permutations.map fun perm => dot a perm.toArray)
  let mut atLeast := 0
  let mut count := 0
  for a in contributions[0]! do
    for b in contributions[1]! do
      count := count + 1
      if a + b ≥ observed then atLeast := atLeast + 1
  return (minLoss / rs.size.toFloat, maxLoss / rs.size.toFloat, atLeast.toFloat / count.toFloat)

def reportFold (variant : String) (source target : Array Record) : IO (Array String) := do
  let training := source[0]!.study.label
  let test := target[0]!.study.label
  let observed := target.map (·.gir)
  let mut rows := #[]
  for model in #[Model.constant, .glucose, .insulin, .homa, .separate] do
    let some predictions := predict model source target
      | throw (IO.userError s!"Unable to fit {model.label} for {training} to {test}")
    let rank := spearman predictions observed
    let bounds := if isCopenhagen target then
        let (lo, hi, tail) := linkage target predictions observed
        s!"{lo},{hi},{if rank.isSome then toString tail else "NA"}"
      else "NA,NA,NA"
    let bias := mean predictions - mean observed
    rows := rows.push s!"{variant},{training},{test},{source.size},{target.size},{model.label},\
      {mae predictions observed},{rmse predictions observed},{bias},{(rank.map toString).getD "NA"},{bounds}"
  return rows

def diagnosticRow (r : Array Record) : String :=
  let outside := r.countP (fun p => p.lateGlucose < 70 || p.lateGlucose > 110)
  let late := mean (r.map (·.lateInsulin))
  let fasting := mean (r.map (·.insulin))
  s!"{r[0]!.study.label},{r.size},{mean (r.map (·.glucose))},{fasting},{mean (r.map (·.gir))},\
     {mean (r.map (·.lateGlucose))},{late},{outside}"

def run : IO UInt32 := do
  let path ← NutriForm.Paths.data "build/clamp-ir/participants.tsv"
  let lines ← IO.FS.lines path
  unless lines[0]? == some header do
    throw (IO.userError "Invalid clamp TSV header")
  let records ← (lines.extract 1 lines.size).mapIdxM fun k line => do
    let some r := parse line | throw (IO.userError s!"Invalid clamp record at TSV line {k+2}")
    return r
  let ohashi := records.filter (·.study == .ohashi)
  let nicolaisen := records.filter (·.study == .nicolaisen)
  unless ohashi.size == 121 && ohashi.countP (·.modelOutlier) == 8 &&
      nicolaisen.countP (·.group == 2) == 5 && nicolaisen.countP (·.group == 3) == 6 do
    throw (IO.userError "Unexpected clamp study coverage")
  let clamped := ohashi.filter fun r => 70 ≤ r.lateGlucose && r.lateGlucose ≤ 110
  let mut results := #["analysis,training_study,held_out_study,training_n,test_n,model,\
    mae_mg_kg_min,rmse_mg_kg_min,bias_mg_kg_min,spearman,linkage_min_mae,linkage_max_mae,linkage_rank_upper_tail"]
  for (label, a) in #[("all",ohashi), ("ohashi_late_glucose_70_110",clamped)] do
    results := results ++ (← reportFold label a nicolaisen) ++ (← reportFold label nicolaisen a)
  let diagnosticHeader := "study,n,mean_fasting_glucose_mg_dl,mean_fasting_insulin_uu_ml,\
    mean_gir_mg_kg_min,mean_late_glucose_mg_dl,mean_late_insulin_uu_ml,late_glucose_outside_70_110"
  let diagnoses := String.intercalate "\n" [diagnosticHeader, diagnosticRow ohashi, diagnosticRow nicolaisen]
  NutriForm.Paths.writeReport "clamp-transfer-diagnostics.csv" (diagnoses ++ "\n")
  NutriForm.Paths.writeReport "clamp-transfer.csv" (String.intercalate "\n" results.toList ++ "\n")
  IO.println s!"Clamp transfer completed over {records.size} independent participant visits and two studies."
  return 0

#guard (parse "Nicolaisen2025\t0\t1\t1\t1\t1\t1\t0").isNone
#guard (ranks #[1, 2, 2, 5]) == #[-1.5, 0, 0, 1.5]
#guard spearman #[1, 2, 2, 5] #[7, 4, 4, 1] == some (-1)

end NutriForm.Validation.ClampTransfer
