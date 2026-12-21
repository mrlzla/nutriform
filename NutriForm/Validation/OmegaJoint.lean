module
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Validation.CertifiedLogistic
public import NutriForm.Validation.DecimalFormat
public import NutriForm.Validation.InputTable
public import NutriForm.Numbers
public import NutriForm.Paths

/-! Conditional associations at examination and out-of-cycle prediction of subsequent
    cardiovascular mortality. Dietary 18:2 is a proxy. No causal mediation is assumed. -/
@[expose] public section
namespace NutriForm.Validation.OmegaJoint

open VascularRisk (Row Vec)

def header := "year\tstratum\tpsu\tunits\tage\tmale\tbmi\tsbp\tsmoking\tdiabetes\tprior\tevent\tweight\tepa\tara\tla\tdha\tKCAL\tPROT\tTFAT\tSFAT\tALCO\tP182\tP183\tP205\tP226\tboth_KCAL\tboth_PROT\tboth_TFAT\tboth_SFAT\tboth_ALCO\tboth_P182\tboth_P183\tboth_P205\tboth_P226"

def cycles : List Nat := [2003,2011,2013]

structure Sample where
  year : Nat
  w : Float
  core : Vec
  food : Vec
  both : Option Vec
  logEPA : Float
  balance : Float
  event : Float
  prior : Bool

def number (s : String) : Option Float := do
  let x ← CLI.parseFloat s
  guard (x ≥ 0)
  return x

def parse (line : String) : Option Sample := do
  let xs := line.splitOn "\t"
  guard (xs.length == 35)
  let year ← (← xs.head?).toNat?
  let [age,sex,bmi,sbp,smoke,dm,prior,event,w,epa,ara,la,dha] ←
    ((xs.drop 4).take 13).mapM number | none
  guard (cycles.contains year && age ≥ 40 && age < 80 && [w,bmi,sbp,epa,ara,la,dha].all (· > 0) &&
    [sex,smoke,dm,prior,event].all (fun v => v == 0 || v == 1))
  let food ← ((xs.drop 17).take 9).mapM number
  let extra := xs.drop 26
  let both ← if extra.all (· == "NA") then pure none else do
    let day ← extra.mapM number
    pure (some day.toArray)
  let core := #[1.0,(age-60)/10,sex,(bmi-28)/5,(sbp-130)/20,smoke,dm,prior]
  return ⟨year,w,core,food.toArray,both,(epa/50).log,(ara/epa/15).log,event,prior == 1⟩

inductive Model where
  | core | diet | high | interaction | epa | balance
  deriving BEq

def specs : List (String × Model) :=
  [("context",.core),("diet",.diet),("high",.high),("interaction",.interaction),
   ("epa",.epa),("ara_epa",.balance)]

def features (r : Sample) (both : Bool) (m : Model) : Option Vec := do
  let v ← if both then r.both else some r.food
  let [k,protein,fat,sfa,alcohol,la,ala,epa,dha] := v.toList | none
  guard (k > 0 && fat+1e-6 ≥ sfa+la)
  let pct := 900*la/k
  let dose := (pct-6)/5
  let marine := ((1+10*(epa+dha))/2).log
  let context := r.core ++ #[(k/2000).log,(400*protein/k-16)/5,(900*fat/k-35)/10,
    (900*(fat-sfa-la)/k-17)/5,700*alcohol/k/5,900*ala/k-0.7,marine]
  let diet := context.push dose
  let x := match m with
    | .core => context
    | .diet => diet
    | .high => context.push (if pct ≥ 10 then 1 else 0)
    | .interaction => diet.push (dose*marine)
    | .epa => diet.push r.logEPA
    | .balance => diet.push r.balance
  guard (x.all Float.isFinite)
  return x

def design (rows : Array Sample) (both weighted marker : Bool) (m : Model) :
    Option (Array Row) := do
  let totals := cycles.map fun year =>
    (year,((rows.filter (·.year == year)).map (·.w)).sum)
  rows.mapM fun r => do
    let total ← totals.lookup r.year
    guard (total > 0)
    return ⟨← features r both m,if marker then r.logEPA else r.event,
      if weighted then r.w/total else 1⟩

def csvHeader := "sample,target,model,training,excluded,n_train,events_train,n_test,events_test,observed_mean,predicted_mean,mse,mae,auc,diet_coef,extra_coef"

def score (rows : Array Sample) (year : Nat) (label : String) (both weighted marker : Bool)
    (name : String) (m : Model) : Option String := do
  let train := rows.filter (·.year != year)
  let test := rows.filter (·.year == year)
  let sources := cycles.filter (· != year)
  guard (sources.all fun id => train.any (·.year == id))
  let x ← design train both weighted marker m
  let hold ← design test both weighted marker m
  -- Both fits return coefficients only after an exact check of the penalized optimum.
  let (b,predict) ← if marker then do
      let b ← VerifiedLinear.fit x 1
      pure (b,fun v => some (Statistics.dot v b))
    else do
      let f ← Logistic.fit x 1
      pure (f.beta,Logistic.predict f)
  let total := (hold.map (·.w)).sum
  guard (total > 0 && b.all Float.isFinite)
  let mut obs := 0.0
  let mut pred := 0.0
  let mut loss := 0.0
  let mut absLoss := 0.0
  let mut scores := #[]
  for r in hold do
    let estimate ← predict r.x
    guard estimate.isFinite
    let err := estimate-r.y
    obs := obs+r.w*r.y
    pred := pred+r.w*estimate
    loss := loss+r.w*err*err
    absLoss := absLoss+r.w*err.abs
    scores := scores.push (VascularRisk.Score.mk estimate (r.y == 1) r.w)
  let auc ← if marker then pure "NA" else do formatG (← VascularRisk.auc scores)
  let events := fun (panel : Array Sample) => toString (panel.filter (·.event == 1)).size
  let [observed,predicted,mse,mae] ← [obs,pred,loss,absLoss].mapM (fun v => formatG (v/total)) | none
  let coef := fun i => if h : i < b.size then formatG b[i] else some "NA"
  return String.intercalate "," [label,if marker then "log_epa" else "death54",name,
    String.intercalate "|" (sources.map toString),toString year,toString train.size,events train,
    toString test.size,events test,observed,predicted,mse,mae,auc,← coef 15,← coef 16]

def run : IO UInt32 := do
  let path ← Paths.data "build/omega-joint/panel.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Missing omega-joint panel. Run make prepare-omega-joint on the prepared host."
    return 2
  let some panel ← InputTable.read path header parse "invalid measurement" | return 2
  -- Exact certificates dominate the run time and the fits are independent.
  let mut fits := #[]
  for (label,both,weight,primary) in [("day1",false,true,false),("unweighted",false,false,false),
      ("both",true,true,false),("no_prior",false,true,true)] do
    let rows := panel.filter fun r => (!both || r.both.isSome) && (!primary || !r.prior)
    for year in cycles do
      for marker in [true,false] do
        for (name,m) in specs do
          if marker && (m == .epa || m == .balance) then continue
          fits := fits.push (s!"{label}, model {name}, marker {marker}, exclusion {year}",
            Task.spawn fun _ => score rows year label both weight marker name m)
  let mut output := #[csvHeader]
  for (fold,task) in fits do
    let some result := task.get | do
      IO.eprintln s!"Cannot fit, certify or score omega-joint {fold}."
      return 1
    output := output.push result
  for line in output do IO.println line
  return 0
end NutriForm.Validation.OmegaJoint
