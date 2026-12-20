module
public import NutriForm.Paths
public import NutriForm.Validation.MealContext

/-! Complete-study transfer for meal context. Nutrients are scored only
    where recorded. The single-source fiber check is participant-disjoint. -/
@[expose] public section
namespace NutriForm.Validation.ContextTransfer
open MealContext
open PersonalTransfer (Target Fit)

def columns := PersonalTransfer.columns ++ "\tprotein\tfat\tfiber\texercise_minutes\tgap_minutes"

def load : IO (Option MealContext.Panel) := do
  let path ← NutriForm.Paths.data "build/sensor-panel/context.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Run python3 -B scripts/prepare_meal_context.py"
    return none
  let header :: lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" | return none
  unless header == columns do IO.eprintln "Unexpected context columns"; return none
  let mut panel := #[]
  for line in lines do
    let some r := MealContext.parse line | do IO.eprintln s!"Invalid input at row {panel.size+2}"; return none
    panel := panel.push r
  return some panel

structure Point where
  row : MealContext.Row
  n : Nat
  observed : Float
  prior : Float
  prediction : Float
  radius : Float
  deriving Inhabited

def replay (target : Target) (test : MealContext.Panel) (f : Fit)
    (slopes : List Calibration) : Option (Array Point) := do
  let initial ← start f slopes
  let mut states : Std.HashMap (String × Nat × Nat) (MealContext.Profile × Float) := {}
  let mut out := #[]
  for row in test do
    let r := row.old
    let key := (r.study,r.person,r.session)
    let (state,cumulative) := states.getD key (initial,0)
    let p ← predict state r.x row.extra
    let n := state.base.state.count
    let radius := PersonalTransfer.personalRadius f n cumulative
    let y := target.value r
    let estimate := p.added.estimate
    out := out.push ⟨row,n,y,p.base.estimate,estimate,radius⟩
    states := states.insert key (← learn state r.x row.extra y, cumulative+(y-estimate).abs)
  return out

def header := "study,target,subset,model,reference,people,meals,reference_mae,model_mae,gain,gain_se,people_better,bias,coverage,mean_radius"

def summary (study : String) (target : Target) (subset name ref : String)
    (points : Array Point) : Option String := do
  let mut sums : Std.HashMap Nat (Nat × Float × Float × Float × Float × Float) := {}
  for p in points do
    guard (p.row.old.study == study && p.n > 0)
    let id := p.row.old.person
    let (n,a,b,c,h,r) := sums.getD id (0,0,0,0,0,0)
    let err := p.prediction-p.observed
    sums := sums.insert id (n+1,a+(p.prior-p.observed).abs,b+err.abs,c+err,
      h+(if err.abs ≤ p.radius then 1 else 0),r+p.radius)
  guard (sums.size > 1)
  let per := sums.toArray.map fun (_,n,a,b,c,h,r) =>
    let k := Float.ofNat n
    (a/k,b/k,c/k,h/k,r/k)
  let avg := fun f => MealHistory.mean (per.map f)
  let gains := per.map fun (a,b,_) => a-b
  let g := MealHistory.mean gains
  let m := Float.ofNat gains.size
  let se := ((gains.map fun x => (x-g)*(x-g)).sum/(m*(m-1))).sqrt
  let descr := s!"{study},{target.label},{subset},{name},{ref},{sums.size},{points.size}"
  let score := s!"{avg (·.1)},{avg (·.2.1)},{g},{se},{(gains.filter (· > 0)).size}"
  return s!"{descr},{score},{avg (·.2.2.1)},{avg (·.2.2.2.1)},{avg (·.2.2.2.2)}"

def eligible (b : Block) (r : Point) : Bool :=
  r.n > 0 && (features b r.row.old.x r.row.extra).isSome

/-- Fiber is available only in CGMacros. Keep the four-study benchmark's
    baseline and other coefficients trained outside that entire study. -/
def fiberCheck (test : MealContext.Panel) (target : Target) (f : Fit)
    (mixed : Calibration) (subset : String) : Option String := do
  guard (test.all (·.old.study == "CGMacros"))
  let mut out := #[]
  for i in [:5] do
    let src := test.filter (fun r => r.old.person % 5 != i)
    let tgt := test.filter (fun r => r.old.person % 5 == i)
    let ids := (src.map (·.old.person)).toList.eraseDups
    guard (tgt.all fun r => !(ids.contains r.old.person))
    let previous ← replay target src f [mixed]
    let train := previous.map fun p => Sample.mk p.row (p.observed-p.prediction)
    let fiber ← calibrate train .fiber "participant-test"
    let baseline ← replay target tgt f [mixed]
    let revised ← replay target tgt f [mixed,fiber]
    let paired := revised.zipWith (fun a b => {a with prior := b.prediction}) baseline
    out := out ++ paired.filter (fun a => eligible .fiber a && eligible .mixture a)
  summary "CGMacros" target subset "fiber_internal" "combinations" out

def fold (data : MealContext.Panel) (study : String) (target : Target)
    (subset : String) : Option (List String) := do
  let train := data.filter (·.old.study != study)
  let test := data.filter (·.old.study == study)
  let base ← PersonalTransfer.fit (train.map Row.old) study target
  let samples ← training train target base study
  let models ← blocks.mapM fun block => calibrate samples block study
  let joint ← replay target test base models
  let mut results := [← summary study target subset "combined" "previous" (joint.filter (·.n > 0))]
  for model in models do
    let matched := joint.filter (eligible model.block)
    if matched.isEmpty then continue
    let single := (← replay target test base [model]).filter (eligible model.block)
    results := results ++ [← summary study target subset model.block.label "previous" single]
    let reduced ← replay target test base (models.filter (·.block != model.block))
    let aligned := (reduced.filter (eligible model.block))
    guard (aligned.size == matched.size)
    let paired := matched.zipWith (fun a b => {a with prior := b.prediction}) aligned
    results := results ++ [← summary study target subset "combined" ("without_" ++ model.block.label) paired]
    if model.block == .mixture then
      let main ← calibrate samples .nutrients study
      let linear := (← replay target test base [main]).filter (eligible .nutrients)
      guard (single.size == linear.size)
      let interactions := single.zipWith (fun a b => {a with prior := b.prediction}) linear
      results := results ++ [← summary study target subset "combinations" "protein_fat" interactions]
      if study == "CGMacros" then
        results := results ++ [← fiberCheck test target base model subset]
  return results

def report (data : MealContext.Panel) : Option (List String) := do
  let mut result := [header]
  for subset in ["all","1_to_200g"] do
    let rows := if subset == "all" then data else
      data.filter (fun r => 1 ≤ r.old.x.carbs && r.old.x.carbs ≤ 200)
    for target in [Target.average,.peak] do
      for study in MealHistory.studies do
        result := result ++ (← fold rows study target subset)
  return result

def run : IO UInt32 := do
  let some data ← load | return 2
  let some results := report data | do IO.eprintln "Incomplete cohorts or failed context calibration"; return 1
  for line in results do IO.println line
  return 0

end NutriForm.Validation.ContextTransfer
