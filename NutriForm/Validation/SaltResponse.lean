module
public import NutriForm.Validation.MechanismResult
public import NutriForm.Validation.StudyRegistry
public import NutriForm.Numbers
meta import NutriForm.Validation.MechanismResult
meta import NutriForm.Validation.StudyRegistry
meta import NutriForm.Numbers

/-! Cohort contrasts in achieved 24-hour urinary sodium and potassium and a
    separate mass-balance ledger for explicitly specified exposure scenarios. -/
@[expose] public section
namespace NutriForm.Validation.SaltResponse

structure Electrolytes where
  sodium : Float
  potassium : Float
  deriving Repr

def Electrolytes.sub (a b : Electrolytes) : Electrolytes :=
  ⟨a.sodium - b.sodium, a.potassium - b.potassium⟩

def Electrolytes.finite (x : Electrolytes) : Bool :=
  x.sodium.isFinite && x.potassium.isFinite

def Electrolytes.nonnegative (x : Electrolytes) : Bool :=
  x.finite && x.sodium >= 0 && x.potassium >= 0

/-- Daily fluxes in mmol/day. `otherLoss` can include fecal excretion and
    unmeasured loss if separately estimated. -/
structure Day where
  intake : Electrolytes
  sweatLitres : Float
  sweatMmolPerLitre : Electrolytes
  otherLoss : Electrolytes

def Day.afterNonrenalLoss (d : Day) : Option Electrolytes := do
  guard (d.intake.nonnegative && d.otherLoss.nonnegative &&
    d.sweatMmolPerLitre.nonnegative && d.sweatLitres.isFinite && d.sweatLitres >= 0)
  let sweatLoss : Electrolytes := ⟨d.sweatLitres * d.sweatMmolPerLitre.sodium,
    d.sweatLitres * d.sweatMmolPerLitre.potassium⟩
  let remaining := (d.intake.sub sweatLoss).sub d.otherLoss
  guard remaining.finite
  return remaining

/-- Net daily change in body stores with measured urinary excretion. -/
def Day.bodyBalance (d : Day) (urine : Electrolytes) : Option Electrolytes := do
  guard urine.nonnegative
  let balance := (← d.afterNonrenalLoss).sub urine
  guard balance.finite
  return balance

/-- Solve the ledger for urine under zero net storage, conditional on the
    supplied losses. A negative required excretion makes steady state infeasible. -/
def Day.steadyStateUrine (d : Day) : Option Electrolytes := do
  let urine ← d.afterNonrenalLoss
  guard urine.nonnegative
  return urine

structure Slopes where
  sodium : Float
  potassium : Float
  deriving Repr

/-- Each coefficient is nonnegative. The potassium feature has the opposite sign. -/
def Slopes.sbp (slopes : Slopes) (deltaUrine : Electrolytes) : Float :=
  slopes.sodium * deltaUrine.sodium - slopes.potassium * deltaUrine.potassium

/-- Apply an explicit relative sodium sensitivity to the fitted cohort slope.
    Steady state is a scenario assumption and the sensitivity is supplied externally. -/
def scenario (slopes : Slopes) (sodiumSensitivity : Float)
    (reference intervention : Day) : Option Float := do
  guard ([slopes.sodium, slopes.potassium, sodiumSensitivity].all
    (fun x => x.isFinite && x >= 0))
  let exposure := (← intervention.steadyStateUrine).sub (← reference.steadyStateUrine)
  let adjusted : Slopes := ⟨slopes.sodium * sodiumSensitivity, slopes.potassium⟩
  let change := adjusted.sbp exposure
  guard change.isFinite
  return change

structure Contrast where
  study : String
  contrast : String
  urineChange : Electrolytes
  sbpChange : Float
  deriving Repr

def scalar (s : String) : Option Float := do
  let r ← CLI.parseRat s
  let v := Float.ofInt r.num / Float.ofNat r.den
  guard v.isFinite
  return v

def parse (fields : List String) : Option Contrast := do
  let [study, contrast, unit, sodium, potassium, sbp, source, location] := fields | none
  guard (StudyRegistry.token study && StudyRegistry.token contrast &&
    source.startsWith "https://doi.org/" && !location.isEmpty)
  let sodium ← scalar sodium
  let potassium ← scalar potassium
  let urine : Electrolytes ← match unit with
    | "mmol/24h" => some ⟨sodium, potassium⟩
    | "g/24h" => some ⟨1000 * sodium / 22.98976928, 1000 * potassium / 39.0983⟩
    | _ => none
  guard urine.finite
  return ⟨study, contrast, urine, ← scalar sbp⟩

def panel : Option (List Contrast) := do
  let studies ← (StudyRegistry.read "salt-response"
    (include_str "../../data/curated/studies/salt-response.tsv")
    ["study", "contrast", "urine_unit", "delta_urine_na", "delta_urine_k", "delta_sbp_mmhg",
      "source", "location"] parse).toOption
  guard (StudyRegistry.unique studies (fun r => (r.study, r.contrast)))
  return studies

def withinStudyMean (groups : List (List Contrast)) (value : Contrast → Float) : Float :=
  (groups.map fun rows => (rows.map value).sum / rows.length.toFloat).sum

/-- Constrained least squares through zero. The minimum for two nonnegative
    coefficients lies at the unconstrained optimum, on an axis, or at zero. -/
def fit (groups : List (List Contrast)) : Option (Slopes × Slopes) := do
  guard (groups.length >= 2 && groups.all (!·.isEmpty))
  let weighted := withinStudyMean groups
  let x := fun (r : Contrast) => r.urineChange.sodium
  let z := fun (r : Contrast) => -r.urineChange.potassium
  let xx := weighted (fun r => x r * x r)
  let zz := weighted (fun r => z r * z r)
  let xz := weighted (fun r => x r * z r)
  let xy := weighted (fun r => x r * r.sbpChange)
  let zy := weighted (fun r => z r * r.sbpChange)
  let determinant := xx * zz - xz * xz
  guard (determinant > 0 && [xx, zz, xz, xy, zy, determinant].all Float.isFinite)
  let baseline : Slopes := ⟨max 0 (xy / xx), 0⟩
  let potassiumOnly : Slopes := ⟨0, max 0 (zy / zz)⟩
  let joint : Slopes := ⟨(xy * zz - zy * xz) / determinant, (zy * xx - xy * xz) / determinant⟩
  let candidates := if joint.sodium >= 0 && joint.potassium >= 0 then [potassiumOnly, joint]
    else [potassiumOnly]
  let loss := fun (slopes : Slopes) => weighted fun r =>
    let error := slopes.sbp r.urineChange - r.sbpChange
    error * error
  let extended := candidates.foldl (fun best next => if loss next < loss best then next else best)
    baseline
  return (baseline, extended)

/-- Each fold excludes every contrast of one trial, including shared placebo arms. -/
def results : Option (List MechanismResult) := do
  let rows ← panel
  let studies := (rows.map (·.study)).eraseDups
  guard (studies.length >= 5)
  let folds ← studies.mapM fun heldOut => do
    let training := studies.filter (· != heldOut)
    let (baseline, extended) ← fit (training.map fun id => rows.filter (·.study == id))
    let predictions := (rows.filter (·.study == heldOut)).map fun r =>
      (⟨"salt-response", heldOut, training, "mmHg", r.sbpChange,
        baseline.sbp r.urineChange, extended.sbp r.urineChange⟩ : MechanismResult)
    guard (predictions.all MechanismResult.valid)
    return predictions
  return folds.flatten

#guard results.any (fun rows => rows.length == 11 && (rows.map (·.study)).eraseDups.length == 7)

#guard
  let d : Day := ⟨⟨100, 60⟩, 0.5, ⟨20, 4⟩, ⟨5, 5⟩⟩
  (d.steadyStateUrine.any fun u => u.sodium == 85 && u.potassium == 53) &&
  ((d.bodyBalance ⟨90, 55⟩).any fun b => b.sodium == -5 && b.potassium == -2) &&
  ({d with sweatLitres := 5}).steadyStateUrine.isNone

#guard
  let reference : Day := ⟨⟨100, 60⟩, 0.5, ⟨20, 4⟩, ⟨5, 5⟩⟩
  let intervention := {reference with intake := ⟨80, 70⟩}
  scenario ⟨0.125, 0.125⟩ 0.5 reference intervention == some (-2.5) &&
  scenario ⟨0.125, 0.125⟩ 1.5 reference intervention == some (-5) &&
  (scenario ⟨0.125, 0.125⟩ (-1) reference intervention).isNone

end NutriForm.Validation.SaltResponse
