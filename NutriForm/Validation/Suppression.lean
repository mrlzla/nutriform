module
public import NutriForm.Validation.InputTable
public import NutriForm.Paths
public import NutriForm.Insulin.OralRecovery
public import NutriForm.Validation.MealHistory

/-! Standardize only the overlapping visit measurements. The two Metwally
    recruitment groups always travel together in a whole-study split. -/
@[expose] public section
namespace NutriForm.Validation.Suppression
open Insulin.OralRecovery
open MealHistory (scalar mean)

inductive Study where
  | hall | metwally
  deriving Inhabited, BEq

def Study.label : Study → String
  | .hall => "Hall"
  | .metwally => "Metwally"

def Study.infusion : Study → Float
  | .hall => 240
  | .metwally => 267

structure Subject where
  study : Study
  cohort : String
  id : Nat
  glucose : Curve
  sspg : Float
  homa : Option Float
  clinical : Option Float
  gap : Option Nat
  g60 : Option Float
  g90 : Option Float
  deriving Inhabited

/-- Protocol-specific net clearance in mL per square metre per minute. -/
def Subject.clearance (s : Subject) : Float := 100 * s.study.infusion / s.sspg

def Subject.valid (s : Subject) :=
  s.glucose.valid && s.id > 0 && s.sspg > 0 && s.sspg.isFinite &&
    [s.homa,s.clinical,s.g60,s.g90].all (fun v => v.all fun x => x > 0 && x.isFinite)

def opt (text : String) : Option (Option Float) :=
  if text == "NA" then some none else some <$> scalar text

def hall (line : String) : Option Subject := do
  let [n,a,b,c,y,i,g,f,days] := line.splitOn "\t" | none
  let g0 ← scalar a
  let gap ← if days == "NA" then some none else some <$> days.toNat?
  let measured := (← opt i).map (fun h => h*g0/405)
  let fasting ← scalar g
  let clinical := (← opt f).map (fun h => h*fasting/405)
  return ⟨.hall,"hall",← n.toNat?,⟨g0,← scalar b,← scalar c⟩,← scalar y,
          measured,clinical,gap,none,none⟩

structure Draw where
  id : Nat
  cohort : String
  minute : Int
  glucose : Float
  sspg : Float
  homa : Option Float
  deriving Inhabited

def draw (line : String) : Option Draw := do
  let [n,c,t,g,_,_,y,h,_,_] := line.splitOn "\t" | none
  guard (c == "metwally_initial" || c == "metwally_validation")
  return ⟨← n.toNat?,c,← t.toInt?,← scalar g,← scalar y,← opt h⟩

def metwally (draws : Array Draw) : Option (Array Subject) := do
  let mut groups : Std.HashMap (String × Nat) (Array Draw) := {}
  for r in draws do
    let key := (r.cohort,r.id)
    groups := groups.insert key ((groups.getD key #[]).push r)
  let mut rows := #[]
  for ((cohort,id),g) in groups.toArray do
    let d ← g[0]?
    guard (g.all (fun r => r.sspg == d.sspg && r.homa == d.homa))
    let point : Int → Option Float := fun t => do
      let [r] := (g.filter (·.minute == t)).toList | none
      return Draw.glucose r
    rows := rows.push ⟨.metwally,cohort,id,⟨← point 0,← point 30,← point 120⟩,
      d.sspg,d.homa,d.homa,none,some (← point 60),some (← point 90)⟩
  return rows.qsort fun a b => a.cohort < b.cohort || (a.cohort == b.cohort && a.id < b.id)

def load : IO (Option (Array Subject)) := do
  let a ← NutriForm.Paths.data "build/physiology/hall.tsv"
  let b ← NutriForm.Paths.data "build/stanford-ir/ogtt.tsv"
  unless (← System.FilePath.pathExists a) && (← System.FilePath.pathExists b) do
    IO.eprintln "Run scripts/prepare_hall_ir.py and scripts/prepare_stanford_ir.py."
    return none
  let some h ← InputTable.read a "person\tg0\tg30\tg120\tsspg\tinsulin0\tfasting_g\tfasting_i\tgap_days"
      hall "invalid Hall glucose, insulin or suppression measurement" | return none
  let some draws ← InputTable.read b "subject\tcohort\ttime_min\tglucose_mg_dl\tinsulin_uU_ml\tcpeptide_ng_ml\tsspg_mg_dl\thoma_ir\tmatsuda\thoma_glucose_mg_dl"
      draw "invalid Metwally subject, time or assay measurement" | return none
  let some m := metwally draws | do
    IO.eprintln s!"{b}: missing or duplicate visit times, or inconsistent measurements for one subject"
    return none
  unless h.size == 38 && (h.map (·.id)).toList.eraseDups.length == h.size do
    IO.eprintln s!"{a}: expected 38 unique Hall participants"
    return none
  unless (m.filter (·.cohort == "metwally_initial")).size == 27 && m.size == 44 do
    IO.eprintln s!"{b}: expected 44 Metwally participants, 27 in the initial group"
    return none
  let all := h ++ m
  unless all.all Subject.valid do
    IO.eprintln "Invalid glucose profile or nonpositive endpoint in the suppression panel"
    return none
  return some all

def summary (subjects : Array Subject) : Option (Array String) := do
  let mut out := #["cohort,people,appearance_per_min,mean_sspg_mg_dl,mean_net_clearance_ml_m2_min,mean_recovery_per_min,boundary_fits,zero_amplitude,linear_60_mae,model_60_mae,linear_90_mae,model_90_mae"]
  for group in ["hall","metwally_initial","metwally_validation"] do
    let rows := subjects.filter (·.cohort == group)
    guard (!rows.isEmpty)
    for q in [0.010,0.025,0.05] do
      let fits ← rows.mapM fun r => identify r.glucose q
      let errors : Float → (Subject → Option Float) → Option String := fun (t : Float) (get : Subject → Option Float) => do
        let actual ← rows.mapM get
        let linear := rows.map fun r => r.glucose.halfHour + (t-30)/90*(r.glucose.twoHours-r.glucose.halfHour)
        let model := rows.zipWith (fun r f => f.expected r.glucose t) fits
        let mae := fun v => mean (actual.zipWith (fun x y => (x-y).abs) v)
        return s!"{mae linear},{mae model}"
      let held ← if group == "hall" then some ",,," else (do
        return s!"{← errors 60 Subject.g60},{← errors 90 Subject.g90}" : Option String)
      let info := s!"{group},{rows.size},{q},{mean (rows.map (·.sspg))},{mean (rows.map Subject.clearance)}"
      let fitInfo := s!"{mean (fits.map (·.recovery))},{(fits.filter Fit.boundary).size},{(fits.filter (·.amplitude == 0)).size}"
      out := out.push s!"{info},{fitInfo},{held}"
  return out

def run : IO UInt32 := do
  let some rows ← load | return 2
  let some lines := summary rows | do
    IO.eprintln "Glucose recovery fit failed. Check baseline, 30- and 120-minute values and held-out visits."
    return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.Suppression
