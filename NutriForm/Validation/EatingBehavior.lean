module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingCohort
public import NutriForm.Numbers

/-! Cohort-excluded forecasts of subsequent intake and experimental contrast transfers. -/
public section
namespace NutriForm.Validation.EatingBehavior
open VascularRisk (Vec Row)

structure Recall where
  cycle : Nat
  weight : Float
  age : Float
  male : Float
  income : Float
  insecure : Float
  kcal : Float
  first : Float
  last : Float
  occasions : Float
  late : Float
  variety : Float
  nextKcal : Float
  nextLate : Float
  nextVariety : Float

structure Ward where
  upf : Bool
  kcal : Float
  protein : Float
  pleasant : Float
  familiar : Float
  pace : Float
  later : Float

inductive RecallOutcome where
  | intake | late | variety
  deriving BEq

def RecallOutcome.label : RecallOutcome → String
  | .intake => "kcal"
  | .late => "late_kcal_share_pp"
  | .variety => "positive_energy_food_codes"

def RecallOutcome.observed : RecallOutcome → Recall → Float
  | .intake => Recall.kcal
  | .late => fun r => 100*r.late
  | .variety => Recall.variety

def RecallOutcome.target : RecallOutcome → Recall → Float
  | .intake => Recall.nextKcal
  | .late => fun r => 100*r.nextLate
  | .variety => Recall.nextVariety

def RecallOutcome.constrain : RecallOutcome → Float → Float
  | .late => fun x => max 0 (min 100 x)
  | .variety => max 1
  | .intake => max 0

inductive RecallModel where
  | history | timing | variety | access | all
  deriving BEq

def RecallModel.label : RecallModel → String
  | .history => "history"
  | .timing => "timing"
  | .variety => "variety"
  | .access => "food_security"
  | .all => "combined"

/-- Feature units are fixed before evaluating any recall cycle. Previous late
    share and variety enter as persistence features only for their own targets. -/
def recallFeatures (outcome : RecallOutcome) (model : RecallModel) (r : Recall) : Vec :=
  let base := #[1,(r.age-45)/20,r.male,(r.income-2)/2,(r.kcal-2000)/1000]
  let hist := match outcome with
    | .intake => base
    | .late => base.push ((r.late-0.1)/0.2)
    | .variety => base.push ((r.variety-10)/5)
  let timing := #[ (r.first-8)/4, (r.last-20)/4, (r.occasions-4)/3 ]
  let timing := if outcome == .late then timing else timing.push ((r.late-0.1)/0.2)
  let variety := if outcome == .variety then #[] else #[(r.variety-10)/5]
  match model with
  | .history => hist
  | .timing => hist ++ timing
  | .variety => hist ++ variety
  | .access => hist.push r.insecure
  | .all => (hist ++ timing ++ variety).push r.insecure

inductive WardModel where
  | history | liking | pace | all
  deriving BEq

def WardModel.label : WardModel → String
  | .history => "history_protein"
  | .liking => "pleasant_familiar"
  | .pace => "eating_rate"
  | .all => "combined"

def wardFeatures (model : WardModel) (r : Ward) : Vec :=
  let hist := #[1,(r.kcal-2500)/500,(r.protein-0.15)/0.05]
  let ratings := #[(r.pleasant-70)/20,(r.familiar-70)/20]
  let rate := (r.pace-35)/15
  match model with
  | .history => hist
  | .liking => hist ++ ratings
  | .pace => hist.push rate
  | .all => (hist ++ ratings).push rate

private def linear {α : Type} (data : Array α) (feature : α → Vec) (response weight : α → Float)
    (ridge : Float) : Option (α → Float) := do
  let b ← VerifiedLinear.fit (data.map fun r => Row.mk (feature r) (response r) (weight r)) ridge
  return fun r => (b.zipWith (· * ·) (feature r)).sum

private def residuals {α : Type} (rows : Array α) (actual pred weight : α → Float) :
    Array (Float × Float) := rows.map fun r => (pred r - actual r, weight r)

private def totalWeight (rows : Array (Float × Float)) : Float := (rows.map Prod.snd).sum

private def radius (errors : Array (Float × Float)) : Option Float := do
  guard (!errors.isEmpty && errors.all fun (e,w) => e.isFinite && w.isFinite && w > 0)
  let cut := 0.8 * totalWeight errors
  let ordered := (errors.map fun (e,w) => (e.abs,w)).qsort (·.1 < ·.1)
  let mut seen := 0.0
  for (e,w) in ordered do
    seen := seen + w
    if seen ≥ cut then return e
  none

structure Score where
  mae : Float
  rmse : Float
  bias : Float
  hit : Float
  halfWidth : Float

private def assess (errors : Array (Float × Float)) (halfWidth : Float) : Option Score := do
  guard (!errors.isEmpty && errors.all fun (e,w) => e.isFinite && w.isFinite && w > 0)
  let avg := fun (f : Float → Float) => (errors.map (fun (e,w) => w*f e)).sum / totalWeight errors
  return ⟨avg Float.abs, (avg fun x => x*x).sqrt, avg id,
    avg (fun x => if x.abs ≤ halfWidth then 1 else 0), halfWidth⟩

private def scoreCsv (s : Score) : String :=
  s!"{s.mae},{s.rmse},{s.bias},{s.hit},{s.halfWidth}"

/-- The excluded cycle supplies no fitted inputs, weights, residuals or tuning.
    Interval widths use source errors with each source cycle left out in turn. -/
def recallReport (data : Array Recall) : Option (List String) := do
  let cycles := [2005, 2007, 2009]
  let mut lines := []
  for testCycle in cycles do
    let train := data.filter (·.cycle != testCycle)
    let test := data.filter (·.cycle == testCycle)
    for outcome in [RecallOutcome.intake,.late,.variety] do
      let actual := outcome.target
      let weight := Recall.weight
      for model in [none, some RecallModel.history, some .timing, some .variety, some .access, some .all] do
        if outcome == .variety && model == some .variety then continue
        let fit := fun (rows : Array Recall) => do
          let pred ← match model with
            | none => some outcome.observed
            | some m => linear rows (recallFeatures outcome m) actual weight 10
          return fun r => outcome.constrain (pred r)
        let point ← fit train
        let mut errors := #[]
        for cv in cycles.filter (· != testCycle) do
          let pred ← fit (train.filter (·.cycle != cv))
          errors := errors ++ residuals (train.filter (·.cycle == cv)) actual pred weight
        let calibrated ← radius errors
        let score ← assess (residuals test actual point weight) calibrated
        let name := (model.map RecallModel.label).getD "persistence"
        lines := s!"recall,{testCycle},{train.size},{test.size},{outcome.label},{name},{scoreCsv score}" :: lines
  return lines.reverse

/-- Each observation in this table comes from a distinct participant. -/
def wardReport (data : Array Ward) : Option (List String) := do
  let mut lines := []
  for holdUpf in [true,false] do
    let train := data.filter (·.upf != holdUpf)
    let test := data.filter (·.upf == holdUpf)
    let study := if holdUpf then "UPF" else "LCLF"
    let actual := Ward.later
    let weight := fun (_ : Ward) => 1.0
    for model in [none, some WardModel.history, some .liking, some .pace, some .all] do
      let fit := fun (rows : Array Ward) => do
        let pred ← match model with
          | none => some Ward.kcal
          | some m => linear rows (wardFeatures m) actual weight 10
        return fun r => max 0 (pred r)
      let point ← fit train
      let errors ← (List.range train.size).toArray.mapM fun i => do
        let leave := (train.take i) ++ (train.extract (i+1) train.size)
        let pred ← fit leave
        let r ← train[i]?
        return (pred r - actual r, 1.0)
      let calibrated ← radius errors
      let score ← assess (residuals test actual point weight) calibrated
      let name := (model.map WardModel.label).getD "persistence"
      lines := s!"ward,{study},{train.size},{test.size},kcal_day,{name},{scoreCsv score}" :: lines
  return lines.reverse

/-- Conditional relative-lift transfer. The reference arm of the excluded
    study serves as an anchor. Its intervention arm is used only for scoring. -/
def relativeLift (control exposed : Float) : Float := exposed / control - 1

/-- Conditional probability transfer on the log-odds scale. -/
def oddsMultiplier (control exposed : Float) : Float :=
  (exposed / (1 - exposed)) / (control / (1 - control))

def shiftedProbability (control factor : Float) : Float :=
  let odds := factor * control / (1 - control)
  odds / (1 + odds)

private def contrastRow (domain source holdout unit : String) (ref pred observed : Float) : String :=
  s!"{domain},{source},{holdout},{unit},{ref},{pred},{observed},{(ref-observed).abs},{(pred-observed).abs}"

def experimentReport : List String :=
  let sourceOdds := ((oddsMultiplier 0.538 0.633).log +
                    (oddsMultiplier (71/123) (87/123)).log) / 2
  let varietyLift := relativeLift 1 1.60
  [contrastRow "proximity" "Hunter2018_studies1_2" "Hunter2019" "probability_near_MMs"
    0.556 (shiftedProbability 0.556 sourceOdds.exp) 0.683,
   contrastRow "offered_variety" "Rolls1984" "Brondel2009_successive" "meal_kcal"
    1195 (1195*(1+varietyLift)) 1682,
   contrastRow "offered_variety" "Rolls1984" "Brondel2009_simultaneous" "meal_kcal"
    1195 (1195*(1+varietyLift)) 1485]

/-- For a standardized one-predictor regression, the source correlation is
    its fitted slope. The test correlation suffices for standardized RMSE.
    The published test summaries supply centering and scale by definition. -/
def reinforcementTransfer (trainCorrelation testCorrelation : Float) : Float :=
  (1 + trainCorrelation*trainCorrelation - 2*trainCorrelation*testCorrelation).sqrt

private def scalar (s : String) : Option Float := do
  let a ← CLI.parseRat s
  let f := Float.ofInt a.num / Float.ofNat a.den
  guard f.isFinite
  return f

private def recallCols := "year\tweight\tage\tmale\tincome\tinsecurity\tenergy\tfirst\tlast\toccasions\tlate\tvariety\tenergy2\tlate2\tvariety2"
private def wardCols := "study\tei\tprotein\tpleasant\tfamiliar\trate\ttarget"

private def parseRecall (line : String) : Option Recall := do
  let year :: raw := line.splitOn "\t" | none
  let cycle ← year.toNat?
  let [w,age,m,income,access,energy,first,last,n,late,variety,y,yLate,yVariety] ← raw.mapM scalar | none
  guard ([2005,2007,2009].contains cycle && age ≥ 20 && w > 0 && income ≥ 0 &&
    [0,1].contains m && [0,1].contains access && energy > 0 && y > 0 &&
    first ≥ 0 && last ≥ first && last < 24 && n ≥ 1 && variety ≥ 1 && yVariety ≥ 1 &&
    0 ≤ late && late ≤ 1 && 0 ≤ yLate && yLate ≤ 1)
  return ⟨cycle,w,age,m,income,access,energy,first,last,n,late,variety,y,yLate,yVariety⟩

private def parseWard (line : String) : Option Ward := do
  let study :: raw := line.splitOn "\t" | none
  let [k,p,pleasant,familiar,pace,y] ← raw.mapM scalar | none
  guard (["UPF","LCLF"].contains study && k > 0 && y > 0 && pace > 0 &&
    0 < p && p < 1 && 0 ≤ pleasant && pleasant ≤ 100 && 0 ≤ familiar && familiar ≤ 100)
  return ⟨study == "UPF",k,p,pleasant,familiar,pace,y⟩

private def readRows {α : Type} (path : System.FilePath) (header : String)
    (parse : String → Option α) : IO (Option (Array α)) := do
  unless ← path.pathExists do
    IO.eprintln s!"Missing {path}. Run python3 scripts/prepare_eating_behavior.py"
    return none
  let col :: lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return none
  unless col == header do
    IO.eprintln s!"Unexpected header in {path}"
    return none
  let mut rows := #[]
  for line in lines do
    let some r := parse line | do
      IO.eprintln s!"Invalid row {rows.size + 2} in {path}"
      return none
    rows := rows.push r
  return some rows

def run (args : List String) : IO UInt32 := do
  let paths ← if args.isEmpty then
      ["build/eating/recall.tsv", "build/eating/ward.tsv"].mapM NutriForm.Paths.data
    else pure args
  let [recallPath, wardPath] := paths | do
    IO.eprintln "Usage: eating-behavior [recall.tsv ward.tsv]"
    return 2
  let some recalls ← readRows recallPath recallCols parseRecall | return 2
  let some ward ← readRows wardPath wardCols parseWard | return 2
  let some results := do return (← recallReport recalls) ++ (← wardReport ward) | do
    IO.eprintln "Eating-behavior fit failed. Check source and excluded groups."
    return 1
  IO.println "dataset,excluded,n_train,n_test,outcome,model,mae,rmse,bias,coverage,half_width"
  for row in results do IO.println row
  IO.println "\nexperiment,source,excluded,outcome,reference,prediction,observed,reference_absolute_error,model_absolute_error"
  for row in experimentReport do IO.println row
  IO.println "\nassociation,source,excluded,source_slope,excluded_correlation,reference_z_rmse,model_z_rmse"
  IO.println s!"food_reinforcement,Epstein2007,CarrEpstein2011,0.40,0.74,1.0,{reinforcementTransfer 0.40 0.74}"
  return 0

end NutriForm.Validation.EatingBehavior
