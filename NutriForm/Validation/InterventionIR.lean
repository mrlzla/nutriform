module
public import NutriForm.Validation.InputTable
public import NutriForm.Validation.VerifiedLinear
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory

/-! Three-visit intervention replay. The feature API accepts only previous
    measurements and diet recorded in the first week of the last interval. -/
@[expose] public section
namespace NutriForm.Validation.InterventionIR

open VascularRisk (Vec Row)
open MealHistory (scalar mean)

structure Assay where
  glucose : Float
  insulin : Float
  ffa : Float
  peptide : Float
  deriving Inhabited

def Assay.valid (s : Assay) :=
  [s.glucose,s.insulin,s.ffa,s.peptide].all (fun v => v.isFinite && v > 0)

def Assay.homa (s : Assay) := s.glucose * s.insulin / 405
def Assay.ratio (s : Assay) := s.peptide / s.insulin

structure History where
  entry : Assay
  prior : Assay
  glucose120 : Float
  fat : Float
  fatDelta : Float
  weightDelta : Float
  carbShare : Float
  liver : Option Float
  deriving Inhabited

structure Record where
  study : String
  person : Nat
  x : History
  homa : Float
  glucose120 : Float
  ffa : Float
  deriving Inhabited

def studies := ["UPF","LCLF","Bath"]
def inputHeader := "base_g\tbase_i\tbase_f\tbase_c\tprior_g\tprior_i\tprior_f\tprior_c\tprior_g120\tfat_kg\tfat_change_kg\tweight_change_kg\tcarb_share\tliver"
def header := "study\tperson\t" ++ inputHeader ++ "\tlater_g\tlater_i\tlater_g120\tlater_f"

def parseHistory (fields : List String) : Option History := do
  let [g,i,f,c,p,j,a,b,v,t,d,w,h] ← (fields.take 13).mapM scalar | none
  let [l] := fields.drop 13 | none
  let liver ← if l == "NA" then some none else some <$> scalar l
  let x := History.mk ⟨g,i,f,c⟩ ⟨p,j,a,b⟩ v t d w h liver
  guard (x.entry.valid && x.prior.valid && v > 0 && t > 0 && t+d > 0 &&
    h ≥ 0 && h ≤ 1 && x.liver.all (fun z => z > 0 && z < 1))
  return x

def parse (line : String) : Option Record := do
  let study :: id :: rest := line.splitOn "\t" | none
  let n ← id.toNat?
  let x ← parseHistory (rest.take 14)
  let [g,i,p,f] ← (rest.drop 14).mapM scalar | none
  guard (studies.contains study && n > 0 && [g,i,p,f].all (· > 0))
  return ⟨study,n,x,g*i/405,p,f⟩

inductive Target where
  | resistance | glucose | ffa
  deriving Inhabited, BEq

def Target.label : Target → String
  | .resistance => "homa1_ir"
  | .glucose => "glucose120_mg_dl"
  | .ffa => "fasting_ffa_mmol_l"

def Target.start (t : Target) (x : History) : Float :=
  match t with
  | .resistance => x.prior.homa
  | .glucose => x.glucose120
  | .ffa => x.prior.ffa

def Target.observed : Target → Record → Float
  | .resistance => Record.homa
  | .glucose => Record.glucose120
  | .ffa => Record.ffa

inductive Model where
  | copy | history | diet | adipose | pancreas | joint | liver
  deriving BEq, Inhabited

def Model.label : Model → String
  | .copy => "carry"
  | .history => "history"
  | .diet => "diet"
  | .adipose => "diet_adipose"
  | .pancreas => "diet_pancreas"
  | .joint => "joint"
  | .liver => "joint_liver"

def Model.features (m : Model) (t : Target) (x : History) : Option Vec := do
  if m == .copy then return #[1]
  let a := x.entry
  let b := x.prior
  let mut v := #[1,Float.log (b.homa/2),Float.log (b.homa/a.homa),(x.glucose120-120)/40]
  if t == .ffa then v := v.push (Float.log (b.ffa/0.5))
  if m == .history then return v
  v := v ++ #[(x.carbShare-0.4)/0.25,x.weightDelta/2]
  if m == .adipose || m == .joint || m == .liver then
    if t != .ffa then v := v.push (Float.log (b.ffa/0.5))
    v := v ++ #[Float.log (b.ffa/a.ffa),(x.fat-20)/15,x.fatDelta,
      (b.ffa*b.insulin)/5-1]
  if m == .pancreas || m == .joint || m == .liver then
    v := v ++ #[Float.log (b.peptide/a.peptide),Float.log (b.ratio/a.ratio)]
  if m == .liver then v := v.push (Float.log ((← x.liver)/0.02))
  guard (v.all Float.isFinite)
  return v

/-- Forecast log change from the last observed visit. Normalize weights so
    each source study has equal influence, with one row per participant. -/
def fit (src : Array Record) (excluded : String) (m : Model) (t : Target)
    (penalty : Float) : Option Vec := do
  guard (!src.isEmpty && src.all (·.study != excluded) && penalty > 0)
  if m == .copy then return #[0]
  let rows ← src.mapM fun r => do
    let x ← m.features t r.x
    let y := Float.log (t.observed r / t.start r.x)
    let weight := 1.0 / Float.ofNat (src.countP (·.study == r.study))
    return Row.mk x y weight
  VerifiedLinear.fit rows penalty

def predict (m : Model) (t : Target) (coef : Vec) (x : History) : Option Float := do
  let vals ← m.features t x
  guard (vals.size == coef.size)
  let v := t.start x * Float.exp ((coef.zipWith (· * ·) vals).sum)
  guard (v.isFinite && v > 0)
  return v

abbrev se := NutriForm.Statistics.seMean

def targets := [Target.resistance,.glucose,.ffa]
def models := [Model.copy,.history,.diet,.adipose,.pancreas,.joint]
def scoreHeader := "sample,train,test,train_n,test_n,target,penalty,model,reference,mae,rmse,bias,mean_log_error_abs,mae_gain,paired_se,people_better,mae_gain_vs_carry"

def evaluate (src test : Array Record) (sample held : String) (t : Target)
    (m base : Model) (penalty : Float) : Option String := do
  guard (test.size > 1 && test.all (·.study == held))
  let coef ← fit src held m t penalty
  let reference ← fit src held base t penalty
  let errors ← test.mapM fun r => do
    let p ← predict m t coef r.x
    let y := t.observed r
    let old ← predict base t reference r.x
    return (p-y,(Float.log (p/y)).abs,(old-y).abs-(p-y).abs,(t.start r.x-y).abs-(p-y).abs)
  let diff := errors.map (·.1)
  let gains := errors.map (·.2.2.1)
  let training := String.intercalate "+" (studies.filter fun s => src.any (·.study == s))
  let key := s!"{sample},{training},{held},{src.size},{test.size},{t.label},{penalty},{m.label},{base.label}"
  let metrics := s!"{mean (diff.map Float.abs)},{(mean (diff.map fun d => d*d)).sqrt},{mean diff},{mean (errors.map (·.2.1))}"
  return s!"{key},{metrics},{mean gains},{se gains},{gains.countP (· > 0)},{mean (errors.map (·.2.2.2))}"

def report (data : Array Record) : Except String (Array String) := do
  unless (data.map fun r => (r.study,r.person)).toList.eraseDups.length == data.size do
    throw "Duplicate participant within an intervention study"
  let mut lines := #[scoreHeader]
  for sample in ["all","ward","liver"] do
    let eligible := data.filter fun r => sample == "all" ||
      (r.study != "Bath" && (sample == "ward" || r.x.liver.isSome))
    for held in studies do
      if held == "Bath" && sample != "all" then continue
      let src := eligible.filter (·.study != held)
      let test := eligible.filter (·.study == held)
      for t in targets do
        for penalty in [10.0,3.0,30.0] do
          for m in (if sample == "liver" then [Model.copy,.diet,.joint,.liver] else models) do
            let base := match m with
              | .copy | .history => Model.copy
              | .diet => if sample == "liver" then Model.copy else Model.history
              | .liver => Model.joint
              | _ => Model.diet
            let some row := evaluate src test sample held t m base penalty
              | throw s!"Intervention {sample}, excluded {held} ({test.size} rows), {t.label}, {m.label}, penalty {penalty}: fit or scoring failed"
            lines := lines.push row
  return lines

def load : IO (Option (Array Record)) := do
  let path ← NutriForm.Paths.data "build/intervention-ir/panel.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Prepare the intervention records with scripts/prepare_intervention_ir.py"
    return none
  InputTable.read path header parse "invalid study, participant, visit or intervention measurement"

def run : IO UInt32 := do
  let some rows ← load | return 2
  match report rows with
  | .error msg => IO.eprintln msg; return 1
  | .ok lines =>
    for line in lines do IO.println line
    return 0

end NutriForm.Validation.InterventionIR
