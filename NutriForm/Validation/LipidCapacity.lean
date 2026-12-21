module
public import NutriForm.Validation.MechanismResult
public import NutriForm.Validation.VerifiedLinear

/-! Whole-study transport of two observable parts of the adipose expandability
hypothesis. The depot series measures redistribution. The biopsy series tests the
incremental value of bioactive lipids conditional on body-weight change. -/
@[expose] public section
namespace NutriForm.Validation.LipidCapacity

structure Contrast where
  study : String
  arm : String
  features : Array Float
  observed : Float
  deriving Repr

def lnChange (before after : Float) : Float := Float.log (after / before)

structure DepotContrast where
  study : String
  arm : String
  fatBefore : Float
  fatAfter : Float
  visceralBefore : Float
  visceralAfter : Float
  hepatic : Float
  adipose : Option Float
  peripheral : Float
  deriving Repr

/-- Fractional visceral expansion beyond the change expected at fixed visceral
share of total fat. The constant mass-to-volume factor cancels within a study. -/
def visceralRedistribution (fatChange visceralChange : Float) : Float :=
  visceralChange - fatChange

def depotContrasts : List DepotContrast := [
  -- Johannsen Table 1. Low-dose EGP and high-dose glucose infusion rate.
  ⟨"Johannsen2014", "overfeeding", 16, 20.2, 0.58, 0.94,
    lnChange 0.46 0.56, none, lnChange 10.91 11.51⟩,
  -- Magkos Tables 1 and 3. Fraction of basal flux remaining under insulin.
  ⟨"Magkos2016", "maintenance", 48.7, 49.0, 1456, 1585,
    lnChange 30 36, some (lnChange 47 51), lnChange 139 161⟩,
  ⟨"Magkos2016", "5 percent loss", 51.0, 46.7, 1409, 1294,
    lnChange 29 25, some (lnChange 48 42), lnChange 235 185⟩,
  -- Yoshino Tables 1 and 3. Stage 1 glucose and palmitate Ra, stage 3 glucose Rd.
  ⟨"Yoshino2020", "diet", 58.2, 42.2, 2306, 1485,
    lnChange 17.07 10.03, some (lnChange 1.78 0.81), lnChange 61.6 30.5⟩,
  ⟨"Yoshino2020", "bypass", 59.1, 43.5, 2463, 1749,
    lnChange 17.44 10.42, some (lnChange 2.24 1.17), lnChange 54.5 29.4⟩]

def depotSeries (endpoint : DepotContrast → Option Float) : List Contrast :=
  depotContrasts.filterMap fun row => do
    let observed ← endpoint row
    let load := lnChange row.fatBefore row.fatAfter
    let redistribution := visceralRedistribution load (lnChange row.visceralBefore row.visceralAfter)
    return ⟨row.study, row.arm, #[load, redistribution], observed⟩

/-- The biopsy panel uses body weight as an available load proxy across all
three trials. The biopsy co-changes complement the load term. -/
def biopsyContrasts : List Contrast := [
  -- Gancheva Table 1 supplies paired percent weight loss for the full cohort;
  -- Figure 1 supplies complete-pair biopsy/clamp log changes (M > 0.01).
  ⟨"Gancheva2019", "2 weeks", #[Float.log 0.932, 0.456373333, 0.297374667], 0.121662667⟩,
  ⟨"Gancheva2019", "12 weeks", #[Float.log 0.826, 1.454769, 0.571694], -0.119868500⟩,
  ⟨"Gancheva2019", "24 weeks", #[Float.log 0.747, 1.057382833, 0.1790515], -0.460306333⟩,
  ⟨"Gancheva2019", "52 weeks", #[Float.log 0.670, 0.123694, -0.436452], -0.486632000⟩,
  -- MISTY Tables 1, 4 and 5, joined by ID and averaged within arm on the log scale.
  ⟨"MISTY2024", "athletes deconditioned", #[0.015193336, -0.0288907, 0.0197865], -0.0164964⟩,
  ⟨"MISTY2024", "diabetes trained", #[-0.028781070, 0.0033822, 0.0654814], -0.1005837⟩,
  -- Dubé Table 1 weight, Tables 2 and 3 total DAG/ceramide, abstract clamp Rd.
  ⟨"Dube2011", "diet", #[lnChange 86.3 78.9, Float.log 0.876, Float.log 1.016], -Float.log 1.206⟩,
  ⟨"Dube2011", "exercise", #[lnChange 84.4 82.7, Float.log 0.591, Float.log 0.639], -Float.log 1.192⟩]

def penalty : Float := 0.01
def sq (x : Float) : Float := x * x

def design (active : List Nat) (r : Contrast) : Array Float :=
  #[(1 : Float)] ++ (active.map fun i => r.features[i]!).toArray

def predict (active : List Nat) (coefficients : Array Float) (r : Contrast) : Float :=
  (coefficients.zipWith (· * ·) (design active r)).sum

def fitFace (active : List Nat) (training : List Contrast) : Option (Array Float × Float) := do
  let rows := training.toArray.map fun r =>
    let weight := 1 / (training.countP (·.study == r.study)).toFloat
    VascularRisk.Row.mk (design active r) r.observed weight
  let beta ← VerifiedLinear.fit rows (penalty * rows.size.toFloat)
  guard ((beta.extract 1 beta.size).all (· ≥ 0))
  let residual := (rows.map fun r => r.w * sq ((beta.zipWith (· * ·) r.x).sum - r.y)).sum
  let loss := residual / (rows.map (·.w)).sum + penalty * (beta.extract 1 beta.size |>.map sq).sum
  return (beta, loss)

/-- Enumerate active sets for the nonnegative slopes. Each active set uses a
verified ridge fit with a free intercept and equal total weight per study. -/
def calibrate (features : List Nat) (training : List Contrast) : Option (Contrast → Float) := do
  let mut best ← fitFace [] training
  let mut bestActive := []
  let activeSets := features.foldr (fun i sets => sets ++ sets.map (i :: ·)) ([[]] : List (List Nat))
  for active in activeSets.drop 1 do
    if let some fit := fitFace active training then
      if fit.2 < best.2 then
        best := fit
        bestActive := active
  return predict bestActive best.1

def holdouts (family : String) (features : List Nat) (rows : List Contrast) :
    Option (List MechanismResult) := rows.mapM fun row => do
  let training := rows.filter (·.study != row.study)
  let baseline ← calibrate [0] training
  let extended ← calibrate features training
  let result : MechanismResult := ⟨family, row.study, (training.map (·.study)).eraseDups, "oriented_ln_ratio", .logRatio,
    row.observed, baseline row, extended row⟩
  guard (MechanismResult.valid result)
  return result

def results : Option (List MechanismResult) := do
  let liver ← holdouts "lipid-capacity-hepatic" [0, 1] (depotSeries (some ∘ DepotContrast.hepatic))
  let adipose ← holdouts "lipid-capacity-adipose" [0, 1] (depotSeries DepotContrast.adipose)
  let peripheral ← holdouts "lipid-capacity-peripheral" [0, 1]
    (depotSeries (some ∘ DepotContrast.peripheral))
  let biopsy ← holdouts "lipid-capacity-biopsy" [0, 1, 2] biopsyContrasts
  return liver ++ adipose ++ peripheral ++ biopsy

end NutriForm.Validation.LipidCapacity
