module
public import NutriForm.Validation.OilContext

/-! Mask the later NHANES cycle at fitting time. Only mortality is prospective.
All markers and dietary inputs are measured at entry. -/
@[expose] public section
namespace NutriForm.Validation.ProcessingCohort
open OilContext (Diet)
open VascularRisk (Vec Row)

structure Panel where
  d : Diet
  grams : Float
  waist : Float
  apo : Float
  crp : Float
  glucose : Float
  insulin : Float
  a1c : Float
  sbp : Float
  deriving Inhabited

def homa (p : Panel) := p.glucose * p.insulin / 405

def core (p : Panel) : Vec :=
  let d := p.d
  #[1,(d.age-60)/10,d.male,d.current,d.former,d.prior,
    d.education-3,d.income-2,d.missingIncome,(d.kcal-2000)/1000]

def diet (p : Panel) : Vec :=
  let a := p.d
  #[OilContext.Term.value a .marked, OilContext.Term.value a .unknown,
    a.kcal / p.grams, OilContext.Term.value a .fiber, OilContext.Term.value a .sat,
    OilContext.Term.value a .drinks, OilContext.Term.value a .meat]

def clinical (p : Panel) : Vec :=
  #[(p.d.bmi-27)/5, (p.waist-95)/10, (p.sbp-125)/20, p.a1c-5.5]

def blood (p : Panel) : Vec :=
  #[(p.apo-100)/25, (homa p).log, (1+p.crp).log]

def markers : List (String × (Panel → Float)) :=
  [("BMI",fun p => p.d.bmi), ("waist_cm",Panel.waist), ("ApoB_mg_dL",Panel.apo),
   ("HOMA_IR",homa), ("CRP_mg_L",Panel.crp)]

/-- Mean-one weight scale used both for fitting and exact verification. -/
def weightScale (rows : Array Row) : Float :=
  Float.ofNat rows.size / (rows.map (·.w)).sum

/-- Same mean-one case weights and unpenalized intercept as the logistic fit. -/
def linear (rows : Array Row) (ridge : Float) : Option Vec := do
  let n := (← rows[0]?).x.size
  guard (n > 0 && ridge > 0 && rows.all fun r => r.x.size == n && r.w > 0 &&
    r.y.isFinite && r.x[0]? == some 1 && r.x.all Float.isFinite)
  let scale := weightScale rows
  let mut lhs := Array.replicate (n*n) 0.0
  let mut rhs := Array.replicate n 0.0
  for i in [1:n] do lhs := lhs.set! (i*n+i) ridge
  for r in rows do
    for i in [:n] do
      let x := scale*r.w*r.x[i]!
      rhs := rhs.modify i (· + x*r.y)
      for j in [:i+1] do lhs := lhs.modify (i*n+j) (· + x*r.x[j]!)
  VascularRisk.solve lhs rhs

abbrev Features := Panel → Vec

def predict (train test : Array Panel) (features : Features) (target : Panel → Float)
    (logistic : Bool) (ridge : Float) : Option Vec := do
  guard (!test.isEmpty && train.all (fun p => p.d.year == 2005 || p.d.year == 2007) &&
    test.all (·.d.year == 2009))
  let rows := train.map fun p => Row.mk (features p) (target p) p.d.weight
  let b ← if logistic then VascularRisk.fit rows ridge else linear rows ridge
  test.mapM fun p => do
    let x := features p
    guard (x.size == b.size)
    let y := if logistic then VascularRisk.probability b x else (b.zipWith (· * ·) x).sum
    guard y.isFinite
    return y

def heart (p : Panel) : Float := if OilContext.event p.d false then 1 else 0

def compareModels (train test : Array Panel) (name ref model : String) (a b : Features)
    (target : Panel → Float) (binary : Bool) (ridge : Float) : Option String := do
  let data := test.map Panel.d
  let avg := OilContext.average data
  let y := test.map target
  let base ← predict train test a target binary ridge
  let pred ← predict train test b target binary ridge
  let loss := fun (v : Vec) => y.zipWith (fun t x =>
    if binary then 1000*(t-x)*(t-x) else (t-x).abs) v
  let s := loss base
  let t := loss pred
  let gain := s.zipWith (· - ·) t
  let se ← OilContext.gainSE data gain
  let extra ← if binary then do
    let rank := fun (v : Vec) =>
      VascularRisk.auc (test.zipWith (fun p x => ⟨x,heart p == 1,p.d.weight⟩) v)
    pure s!"{(train.filter (fun p => heart p == 1)).size},{(y.filter (· == 1)).size},{← rank base},{← rank pred}"
    else pure ",,,"
  let metric := if binary then "Brier_x1000" else "MAE"
  return s!"{name},{train.size},{test.size},{ref},{model},{ridge},{metric},{avg y},{avg pred},{avg s},{avg t},{avg gain},{se},{extra}"

def report (all : Array Panel) : Option (List String) := do
  let train := all.filter (·.d.year < 2009)
  let test := all.filter (·.d.year == 2009)
  guard (train.size + test.size == all.size &&
    [2005,2007,2009].all (fun y => all.any (·.d.year == y)))
  let mut out := ["endpoint,n_train,n_test,reference,model,ridge,metric,observed_mean,predicted_mean,baseline_loss,model_loss,gain,paired_se,events_train,events_test,base_auc,model_auc"]
  let food := fun p => core p ++ diet p
  let c := fun p => core p ++ clinical p
  let labs := fun p => c p ++ blood p
  let full := fun p => labs p ++ diet p
  let composition := fun p => core p ++ (diet p).extract 2 7
  let coded := fun p => core p ++ (diet p).extract 0 2
  for (name,target) in markers do
    out := out ++ [← compareModels train test name "core" "core+food" core food target false 10,
      ← compareModels train test name "composition" "core+food" composition food target false 10,
      ← compareModels train test name "coded" "core+food" coded food target false 10]
  for ridge in [10,100,1] do
    for (ref,model,a,b) in [("core","core+food",core,food),
        ("clinical","clinical+blood",c,labs),("clinical+blood","all",labs,full),
        ("clinical+food","all",fun p => c p ++ diet p,full)] do
      out := out ++ [← compareModels train test "heart_96m" ref model a b heart true ridge]
  -- Exploratory removal of individual panels, keeping every participant fixed.
  for (name,smaller) in [("all-except-coding",fun p => labs p ++ (diet p).extract 2 7),
      ("all-except-composition",fun p => labs p ++ (diet p).extract 0 2),
      ("all-except-ApoB",fun p => c p ++ (blood p).extract 1 3 ++ diet p),
      ("all-except-HOMA",fun p => c p ++ (blood p).eraseIdx! 1 ++ diet p),
      ("all-except-CRP",fun p => c p ++ (blood p).extract 0 2 ++ diet p)] do
    out := out ++ [← compareModels train test "heart_96m" name "all" smaller full heart true 10]
  return out

end NutriForm.Validation.ProcessingCohort
