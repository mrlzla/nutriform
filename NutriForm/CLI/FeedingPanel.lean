module
public import NutriForm.Paths
public import NutriForm.Validation.FeedingPanel
public import NutriForm.CLI.VascularRisk

@[expose] public section
namespace CLI.FeedingPanel
open NutriForm.Validation.FeedingPanel

def cols := "period\tei\tsodium\tprotein_kcal\tcho_kcal\tage\tweight\tfm\tree\tmale\tmet\trq\thunger\tfullness\tei11\tlater\tweek2\tbridge\tw7\tw14\tfat\tmatsuda\tbase_glucose\tbase_insulin\tbase_crp\tglucose\tinsulin\tcrp\tstudy\tperson"

def scalar (s : String) : Option Float := do
  let a ← parseRat s
  let f := Float.ofInt a.num / Float.ofNat a.den
  guard f.isFinite
  return f

def parse (line : String) : Option Period := do
  let (front,back) := (line.splitOn "\t").splitAt 10
  let [per,k,s,p,c,a,w,f,e,m] := front | none
  let [met,rq,h,full,z,l,t,b,x,y,df,q,g0,i0,c0,g1,i1,c1,study,id] := back | none
  let phase ← CLI.VascularRisk.whole per
  let person ← id.toNat?
  let [early,sodium,protein,carb,age,weight,fat,ree,male,to11,last3,week2,to13,w7,w14,matsuda] ←
    [k,s,p,c,a,w,f,e,m,z,l,t,b,x,y,q].mapM scalar | none
  let [activity,r,hunger,fullness] ← [met,rq,h,full].mapM CLI.VascularRisk.optionalNumber | none
  let fatChange ← if df == "NA" then some none else some <$> scalar df
  let [bg,bi,bc,eg,ei,ec] ← [g0,i0,c0,g1,i1,c1].mapM CLI.VascularRisk.optionalNumber | none
  let homa := fun (g i : Option Float) => g.bind (fun x => i.map (fun v => x*v/405))
  let before := homa bg bi
  let after := homa eg ei
  guard ([before,after].all fun v => v.all fun x => x.isFinite && x > 0)
  guard (["UPF","LCLF"].contains study && person > 0 && (phase == 1 || phase == 2) &&
    (male == 0 || male == 1) && weight ≥ fat && hunger.isSome == fullness.isSome &&
    [early,sodium,protein,carb,age,weight,fat,ree,to11,last3,week2,to13,matsuda].all (· > 0))
  return ⟨study == "UPF",person,phase,early,sodium,protein,carb,age,weight,fat,ree,male,
    activity,r,hunger,fullness,to11,last3,week2,to13,w7,w14,fatChange,matsuda,before,bc,after,ec⟩

def complete (data : Panel) : Bool := Id.run do
  for (upf,n) in [(true,20),(false,16)] do
    let a := data.filter (·.upf == upf)
    if a.size != 2*n || (people a).length != n then return false
    for i in people a do
      let [p,q] := (group a i).toList | return false
      if p.phase == q.phase || p.age != q.age || p.male != q.male ||
        p.baseHoma != q.baseHoma || p.baseCRP != q.baseCRP || p.ree != q.ree || p.fat != q.fat || p.weight != q.weight then return false
  return true

def inputPath := NutriForm.Paths.data "build/feeding/panel.tsv"

def loadPanel : IO (Option Panel) := do
  let path ← inputPath
  unless ← System.FilePath.pathExists path do
    IO.eprintln s!"{path}: missing feeding panel. Prepare the two public archives with python3 -B scripts/prepare_feeding_panel.py."
    return none
  let lines := (← IO.FS.readFile path).trimAscii.toString.splitOn "\n"
  unless lines.head? == some cols do IO.eprintln s!"{path}:1: unexpected feeding panel columns"; return none
  let mut data := #[]
  for line in lines.drop 1 do
    let some r := parse line | do IO.eprintln s!"{path}:{data.size+2}: invalid feeding period"; return none
    data := data.push r
  unless complete data do
    IO.eprintln s!"{path}: incomplete or inconsistent crossover pairs (expected 20 UPF and 16 LCLF participants)"
    return none
  return some data

def run : IO UInt32 := do
  let some data ← loadPanel | return 2
  match checkedReport data with
  | .error msg =>
    IO.eprintln s!"{← inputPath}: {msg}"
    return 1
  | .ok lines =>
    for line in lines do IO.println line
    return 0

end CLI.FeedingPanel
