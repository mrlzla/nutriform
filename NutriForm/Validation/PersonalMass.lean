module
public import NutriForm.Validation.InputTable
public import NutriForm.Statistics
public import NutriForm.Validation.FluidPanel
public import NutriForm.Validation.Sensitivity
public import NutriForm.Numbers

/-! Morning-to-morning scale forecasts. Food from a calendar day becomes
available only on the following morning. Each validation fold fits its
population coefficients on a different feeding study. -/
public section
namespace NutriForm.Validation.PersonalMass

structure FoodDay where
  kcal : Float
  carbohydrateG : Float
  sodiumMg : Float
  deriving Inhabited, BEq

private def FoodDay.plus (x y : FoodDay) : FoodDay :=
  ⟨x.kcal + y.kcal, x.carbohydrateG + y.carbohydrateG, x.sodiumMg + y.sodiumMg⟩

private def FoodDay.mean (x : FoodDay) (n : Nat) : FoodDay :=
  let n := Float.ofNat n
  ⟨x.kcal / n, x.carbohydrateG / n, x.sodiumMg / n⟩

structure Baseline where
  restingKcal : Float
  fatKg : Float
  deriving Inhabited, BEq

def Baseline.maintenance (b : Baseline) : Float := 1.5 * b.restingKcal

def Baseline.food (b : Baseline) : FoodDay := ⟨b.maintenance, b.maintenance / 8, 3500⟩

structure Parameters where
  carbohydrateKg : Float
  sodiumKgPerG : Float
  maintenanceGain : Float
  levelGain : Float
  transientRetention : Float
  deriving Inhabited

structure State where
  slowKg : Float := 0
  wetGlycogenKg : Float := 0
  sodiumWaterKg : Float := 0
  transientKg : Float := 0
  maintenanceCorrectionKcal : Float := 0
  deriving Inhabited

def State.scaleKg (s : State) : Float := s.slowKg + s.wetGlycogenKg + s.sodiumWaterKg + s.transientKg

private def clamp (lo hi x : Float) : Float := min hi (max lo x)

/-- Advance one completed day. Wet glycogen includes glycogen itself. Its
energy enters the same budget as the fat and hydrated lean tissue increment. -/
def advance (p : Parameters) (b : Baseline) (s : State) (food : FoodDay) : State :=
  let carbRatio := food.carbohydrateG / b.food.carbohydrateG
  let carbTarget := p.carbohydrateKg * (carbRatio - 1) / (carbRatio + 1)
  let glycogen := s.wetGlycogenKg + 0.5 * (carbTarget - s.wetGlycogenKg)
  let sodiumTarget := p.sodiumKgPerG * clamp (-3.5) 5 ((food.sodiumMg - b.food.sodiumMg) / 1000)
  let water := s.sodiumWaterKg + 0.6 * (sodiumTarget - s.sodiumWaterKg)
  let netKcal := 0.9 * (food.kcal - b.maintenance) - s.maintenanceCorrectionKcal
  let tissueKcal := netKcal - (4200 / 3.7) * (glycogen - s.wetGlycogenKg)
  let fatMassShare := b.fatKg / (b.fatKg + 10.4)
  let kcalPerKg := 9300 * fatMassShare + 1100 * (1 - fatMassShare)
  ⟨s.slowKg + tissueKcal / kcalPerKg, glycogen, water, p.transientRetention * s.transientKg,
    s.maintenanceCorrectionKcal⟩

/-- Update from the just-observed scale reading. The innovation improves the
estimated scale level, its transient offset and the effective energy budget. -/
def observe (p : Parameters) (s : State) (observedKg : Float) : State :=
  let error := observedKg - s.scaleKg
  { s with
    slowKg := s.slowKg + p.levelGain * error
    transientKg := s.transientKg + (0.85 - p.levelGain) * error
    maintenanceCorrectionKcal := clamp (-900) 900 (s.maintenanceCorrectionKcal - p.maintenanceGain * error) }

/-- Re-express a carried state in the release's next period-relative scale. -/
def State.rebase (s : State) (newReferenceKg : Float) : State :=
  { s with slowKg := newReferenceKg - s.wetGlycogenKg - s.sodiumWaterKg - s.transientKg }

/-- Open-loop forecast from the last observed morning and a food plan. The
caller can supply a prospective plan or repeat a completed-day average. -/
def forecast (p : Parameters) (b : Baseline) (s : State) (plan : List FoodDay) : State :=
  plan.foldl (advance p b) s

inductive Study where
  | upf | lclf
  deriving Inhabited, BEq

def Study.label : Study → String
  | .upf => "UPF"
  | .lclf => "LCLF"

structure Day where
  phase : Nat
  day : Nat
  observedKg : Float
  food : Option FoodDay
  deriving Inhabited

structure Person where
  study : Study
  baseline : Baseline
  days : Array Day
  id : Nat

private structure Row where
  study : Study
  person : Nat
  baseline : Baseline
  sample : Day

private def header := "study\tperson\tphase\tday\tresting_kcal\tbaseline_fat_kg\tweight_change_kg\tintake_kcal\tcarbohydrate_g\tsodium_mg"

private def numeric (s : String) : Option Float := do
  let r ← CLI.parseRat s
  let v := Float.ofInt r.num / Float.ofNat r.den
  guard v.isFinite
  return v

private def parseFood (k c s : String) : Option (Option FoodDay) := do
  if k == "NA" && c == "NA" && s == "NA" then return none
  let kcal ← numeric k
  let carbohydrate ← numeric c
  let sodium ← numeric s
  guard (kcal > 0 && kcal < 15000 && carbohydrate ≥ 0 && carbohydrate < 3000 && sodium ≥ 0 && sodium < 40000)
  return some ⟨kcal, carbohydrate, sodium⟩

private def parseRow (line : String) : Option Row := do
  let [label,i,p,d,r,f,w,k,c,s] := line.splitOn "\t" | none
  let study ← match label with
    | "UPF" => some Study.upf
    | "LCLF" => some Study.lclf
    | _ => none
  let i ← i.toNat?
  let p ← p.toNat?
  let d ← d.toNat?
  let r ← numeric r
  let f ← numeric f
  let w ← numeric w
  let food ← parseFood k c s
  guard (i > 0 && p ≥ 1 && p ≤ 2 && d ≥ 1 && d ≤ 14 && r > 0 && r < 10000 &&
    f > 0 && f < 250 && w.abs < 30 && (d != 1 || w == 0))
  return ⟨study,i,⟨r,f⟩,⟨p,d,w,food⟩⟩

private def groupRows (rows : List Row) : Option (List Person) := do
  let ids := (rows.map fun r => (r.study,r.person)).eraseDups
  ids.mapM fun (study,person) => do
    let group := rows.filter fun r => r.study == study && r.person == person
    let first ← group.head?
    guard (group.all (·.baseline == first.baseline))
    let key := fun (d : Day) => (d.phase - 1) * 14 + (d.day - 1)
    let days := (group.map (·.sample)).toArray.qsort fun a b => key a < key b
    guard (days.size == 28 && (days.map key) == (List.range 28).toArray)
    return ⟨study,first.baseline,days,person⟩

def parsePanel (contents : String) : Option (List Person) := do
  let columns :: lines := (contents.splitOn "\n").map (·.trimAscii.toString) | none
  guard (columns == header)
  let rows ← (lines.filter (!·.isEmpty)).mapM parseRow
  groupRows rows

def loadPanel (path : String) : IO (Option (List Person)) := do
  let some rows ← InputTable.read path header parseRow
    "invalid feeding study, day, phase, weight or food measurement" | return none
  let some people := groupRows rows.toList | do
    IO.eprintln s!"{path}: expected two 14-day phases with unique days and consistent baselines per participant"
    return none
  return some people

private structure Issue where
  phase : Nat
  day : Nat
  index : Nat
  horizon : Nat
  personalizedKg : Float
  frozenKg : Float
  persistenceKg : Float
  trendKg : Float
  foodPlan : FoodDay
  deriving Inhabited

private def horizons := [1,3,7]

/-- Produce predictions before opening the current day's intake. Weight
outcomes are attached in a separate pass after these forecasts are issued. -/
private def issue (p : Parameters) (person : Person) : Array Issue := Id.run do
  let b := person.baseline
  let mut personalized : State := {}
  let mut frozen : State := {}
  let mut foodSum : FoodDay := ⟨0,0,0⟩
  let mut nFood := 0
  let mut past : Array Float := #[]
  let mut result := #[]
  for i in [:person.days.size] do
    let sample := person.days[i]!
    let y := sample.observedKg
    if sample.day == 1 then
      personalized := personalized.rebase y
      frozen := frozen.rebase y
      foodSum := ⟨0,0,0⟩
      nFood := 0
      past := #[]
    else
      personalized := observe p personalized y
    past := past.push y
    let average := if nFood == 0 then b.food else foodSum.mean nFood
    if sample.day ≥ 4 then
      for h in horizons do
        if sample.day + h ≤ 14 then
          let plan := List.replicate h average
          let mass := (forecast p b personalized plan).scaleKg
          let base := (forecast p b frozen plan).scaleKg - frozen.scaleKg + y
          let slope := (y - past[past.size - 4]!) / 3
          result := result.push ⟨sample.phase,sample.day,i,h,mass,base,y,y + Float.ofNat h * slope,average⟩
    let food := sample.food.getD average
    personalized := advance p b personalized food
    frozen := advance p b frozen food
    if let some food := sample.food then
      foodSum := foodSum.plus food
      nFood := nFood + 1
  return result

private def observed (person : Person) (x : Issue) : Float := person.days[x.index + x.horizon]!.observedKg

private abbrev mean := NutriForm.Statistics.mean

private def lossSamples (source : List Person) (p : Parameters) :
    Array (Array (Array (Float × Float))) :=
  source.toArray.map fun person =>
    let issues := issue p person
    horizons.toArray.map fun h =>
      (issues.filter (·.horizon == h)).map fun x => (x.personalizedKg, observed person x)

/-- Numerical source MAE with equal participant and horizon weights. -/
def sourceLoss (source : List Person) (p : Parameters) : Float :=
  mean ((lossSamples source p).map fun person =>
    mean (person.map fun horizon => mean (horizon.map fun (predicted, actual) =>
      (predicted - actual).abs)))

private def exactMean (values : Array Rat) : Option Rat := do
  guard (!values.isEmpty)
  return values.sum / values.size

/-- Exact source MAE of the decoded forecasts and observations, including
    subtraction, absolute values, and all three levels of averaging. -/
def exactSourceLoss (source : List Person) (p : Parameters) : Option Rat := do
  let people ← (lossSamples source p).mapM fun person => do
    let horizons ← person.mapM fun horizon => do
      let errors ← horizon.mapM fun (predicted, actual) => do
        let forecast ← Sensitivity.binary64 predicted
        let observed ← Sensitivity.binary64 actual
        return (forecast - observed).abs
      exactMean errors
    exactMean horizons
  exactMean people

def candidates : List Parameters :=
  [0.50,1.30,2.10].flatMap fun carb =>
  [0.04,0.12,0.22].flatMap fun sodium =>
  [75,250,450].flatMap fun maintenanceGain =>
  [0.25,0.50,0.75].flatMap fun levelGain =>
  [0.35,0.65,0.85].map fun retention => ⟨carb,sodium,maintenanceGain,levelGain,retention⟩

def sourceAggregationTolerance : Rat := 1 / 1000000000000

/-- Average prospective source errors within participant and horizon first.
    Compare finite numerical losses exactly and check the winner's MAE aggregation. -/
@[expose] def fit (source : List Person) : Option Parameters := do
  let person ← source.head?
  guard (source.all (fun r => r.study == person.study && r.days.size == 28))
  let scores := candidates.map fun p => (p, Sensitivity.binary64 (sourceLoss source p))
  guard (scores.all (·.2.isSome))
  let best ← scores.minOn? fun row => row.2.getD 0
  let numerical ← best.2
  let exact ← exactSourceLoss source best.1
  guard ((numerical - exact).abs ≤ sourceAggregationTolerance)
  return best.1

private inductive Model where
  | persistence | trend | frozen | adaptiveEnergy | fluidComposition

private def Model.label : Model → String
  | .persistence => "persistence"
  | .trend => "three_day_trend"
  | .frozen => "frozen_energy_fluid"
  | .adaptiveEnergy => "prior_adaptive_energy"
  | .fluidComposition => "prior_fluid_composition"

private def Model.legacy (m : Model) : Bool := match m with
  | .adaptiveEnergy | .fluidComposition => true
  | _ => false

private def asFloat (x : Rat) : Float :=
  Float.ofInt (1000000 * x + 1/2).floor / 1000000

/-- Legacy modules are applied only to the day-7→14 task. A constant schedule
uses the six completed food days at the morning origin. -/
private def legacyForecast (m : Model) (b : Baseline) (x : Issue) : Float :=
  let round := FluidPanel.rounded
  let maintenance := round b.maintenance
  let energy := round x.foodPlan.kcal
  let composition : FluidComposition.Baseline := ⟨maintenance,maintenance/8,3500,round b.fatKg⟩
  let food : FluidComposition.Intake := ⟨energy,round x.foodPlan.carbohydrateG,round x.foodPlan.sodiumMg⟩
  let weights := match m with
    | .adaptiveEnergy =>
      (AdaptiveEnergy.run .rested (List.replicate 13 (energy - maintenance))).map (fun (day : AdaptiveEnergy.Day) => day.closing.mass.weightKg)
    | _ =>
      (FluidComposition.run composition (.rested composition) (List.replicate 13 food)).map
        (fun (day : FluidComposition.Day) => (day.closing.massChange composition).weightKg)
  x.persistenceKg + asFloat ((weights[12]?.getD 0) - (weights[5]?.getD 0))

private def reference (m : Model) (b : Baseline) (x : Issue) : Float := match m with
  | .persistence => x.persistenceKg
  | .trend => x.trendKg
  | .frozen => x.frozenKg
  | .adaptiveEnergy | .fluidComposition => legacyForecast m b x

private def summarize (src tgt : Study) (nSource : Nat) (p : Parameters) (label : String)
    (select : Issue → Bool) (m : Model) (heldout : List (Person × Array Issue)) : Option String := do
  let counts := heldout.toArray.map fun (_, xs) => (xs.filter select).size
  guard (counts.size ≥ 2 && counts.all (· > 0))
  let errors : Array (Float × Float × Float) := heldout.toArray.map fun (person, all) =>
    let paired : Array (Float × Float) := (all.filter select).map fun x =>
      let y := observed person x
      (reference m person.baseline x - y, x.personalizedKg - y)
    (mean (paired.map (fun (a,_) => a.abs)), mean (paired.map (fun (_,b) => b.abs)), mean (paired.map Prod.snd))
  let baseline := mean (errors.map (·.1))
  let personal := mean (errors.map (·.2.1))
  let bias := mean (errors.map (·.2.2))
  let gains := errors.map fun (a,b,_) => a - b
  let gain := mean gains
  let people := Float.ofNat counts.size
  let se := ((gains.map fun v => (v - gain) * (v - gain)).sum / (people * (people - 1))).sqrt
  guard ([baseline,personal,gain,se,bias].all Float.isFinite)
  let metadata := s!"{src.label},{tgt.label},{nSource},{counts.size},{counts.sum},{label},{m.label}"
  let metrics := s!"{baseline},{personal},{gain},{se},{(gains.filter (· > 0)).size},{bias}"
  let parameters := s!"{p.carbohydrateKg},{p.sodiumKgPerG},{p.maintenanceGain},{p.levelGain},{p.transientRetention}"
  return s!"{metadata},{metrics},{parameters}"

private def csvHeader := "train,test,n_train,n_test,forecasts,task,reference,reference_mae_kg,personalized_mae_kg,gain_kg,paired_gain_se_kg,people_better,personalized_bias_kg,carb_amplitude_kg,sodium_amplitude_kg_per_g,maintenance_gain,level_gain,transient_retention"

private def report (people : List Person) : Option (List String) := do
  let mut output := [csvHeader]
  for (src,tgt) in [(Study.upf,Study.lclf), (Study.lclf,Study.upf)] do
    let source := people.filter (·.study == src)
    let test := people.filter (·.study == tgt)
    guard (source.length ≥ 2 && test.length ≥ 2)
    let p ← fit source
    let heldout := test.map fun person => (person, issue p person)
    let references := [Model.persistence,.trend,.frozen,.adaptiveEnergy,.fluidComposition]
    for h in horizons do
      for m in references.filter (!·.legacy) do
        let row ← summarize src tgt source.length p s!"rolling_{h}d" (·.horizon == h) m heldout
        output := output ++ [row]
    let d7 := fun (x : Issue) => x.day == 7 && x.horizon == 7
    for m in references do
      let row ← summarize src tgt source.length p "day7_to_day14" d7 m heldout
      output := output ++ [row]
    for phase in [1,2] do
      let row ← summarize src tgt source.length p s!"day7_to_day14_period{phase}"
        (fun x => d7 x && x.phase == phase) .persistence heldout
      output := output ++ [row]
  return output

def run (path : String) : IO UInt32 := do
  if !(← System.FilePath.pathExists path) then
    IO.eprintln s!"Missing {path}. Run python3 scripts/prepare_personal_mass.py first."
    return 1
  let some people ← loadPanel path | return 2
  let some rows := report people | do
    IO.eprintln s!"{path}: daily mass grid selection or held-out evaluation failed."
    return 1
  for row in rows do IO.println row
  return 0

private def exampleBaseline : Baseline := ⟨1600,25⟩
private def exampleParameters : Parameters := ⟨1.3,0.12,250,0.5,0.65⟩

#guard (advance exampleParameters exampleBaseline {} exampleBaseline.food).scaleKg == 0
#guard let b := exampleBaseline
       let low := advance exampleParameters b {} { b.food with carbohydrateG := 30 }
       let salty := advance exampleParameters b {} { b.food with sodiumMg := 5000 }
       low.wetGlycogenKg < 0 && low.slowKg > 0 && salty.sodiumWaterKg > 0 && salty.slowKg == 0
#guard let after := observe exampleParameters {} 0.5
       after.slowKg > 0 && after.transientKg > 0 && after.maintenanceCorrectionKcal < 0
#guard let a : Person := ⟨.upf,exampleBaseline,(List.range 14).toArray.map fun k =>
         ⟨1,k+1,Float.ofNat k / 10,some exampleBaseline.food⟩,1⟩
       let b := { a with days := a.days.map fun r =>
         if r.day > 7 then { r with observedKg := -7, food := none }
         else if r.day == 7 then { r with food := none } else r }
       let windows := fun person => (issue exampleParameters person).filter (·.day == 7)
       (windows a).size == 3 &&
         ((windows a).map (·.personalizedKg)) == ((windows b).map (·.personalizedKg))

end NutriForm.Validation.PersonalMass
