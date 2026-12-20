module
public import NutriForm.Paths
public import NutriForm.Validation.PersonalTrajectory

/-! Local daily research replay. Two independently fitted source models
    make the same forecast with no imported participant files at runtime. -/
public section
namespace CLI.PersonalDays
open NutriForm.Validation

def header := "day\tweight_kg\tkcal\tprotein_share\tcarb_share\tfiber_per_1000\tdensity\tsodium_mg\thunger\tfullness"

def exportModel (name : String) (m : PersonalTrajectory.Model) : String :=
  let p := m.weight
  let values := m.intake.entry ++ m.intake.food ++ m.intake.rating ++
    #[p.carbohydrateKg,p.sodiumKgPerG,p.maintenanceGain,p.levelGain,p.transientRetention]
  String.intercalate "\t" (name :: values.toList.map toString)

def parseModel (expected line : String) : Option PersonalTrajectory.Model := do
  let name :: numbers := line.splitOn "\t" | none
  guard (name == expected && numbers.length == 32)
  let a := (← numbers.mapM MealHistory.scalar).toArray
  let [c,s,m,l,t] := (a.extract 27 32).toList | none
  return ⟨⟨a.extract 0 4,a.extract 4 14,a.extract 14 27⟩,⟨c,s,m,l,t⟩⟩

def exportModels : IO UInt32 := do
  let dir ← NutriForm.Paths.data "build/feeding/"
  let mass := dir ++ "personal_mass.tsv"
  let intake := dir ++ "personal-intake.tsv"
  unless (← System.FilePath.pathExists mass) && (← System.FilePath.pathExists intake) do
    IO.eprintln s!"Expected both {mass} and {intake}. See docs/PERSONAL.md for the preparation commands."
    return 2
  let some people ← PersonalMass.loadPanel mass | return 2
  let lines := (← IO.FS.readFile intake).trimAscii.toString.splitOn "\n"
  unless lines.head? == some PersonalIntake.header do
    IO.eprintln s!"{intake}:1: unexpected daily intake columns"
    return 2
  let mut daily := #[]
  for line in lines.drop 1 do
    let some day := PersonalIntake.parse line | do
      IO.eprintln s!"{intake}:{daily.size+2}: invalid daily intake record"
      return 2
    daily := daily.push day
  let some all := PersonalIntake.frames daily | do
    IO.eprintln s!"{intake}: each participant needs contiguous days and a constant resting energy expenditure"
    return 2
  for (source,other) in [("UPF","LCLF"),("LCLF","UPF")] do
    let some pop := PersonalIntake.fit (all.filter (·.study == source)) other | do
      IO.eprintln s!"{intake}: cannot calibrate daily intake on {source}"
      return 1
    let some w := PersonalMass.fit (people.filter (·.study.label == source)) | do
      IO.eprintln s!"{mass}: cannot calibrate daily mass on {source}"
      return 1
    IO.println (exportModel source ⟨pop,w⟩)
  return 0

structure Day where
  weight : Float
  log : PersonalIntake.Day
  meal : Option PersonalMass.FoodDay
  deriving Inhabited

def parseDay (ree line : String) : Option Day := do
  let [n,w,k,p,c,f,d,s,h,r] := line.splitOn "\t" | none
  let weight ← MealHistory.scalar w
  guard (weight > 0)
  let parts := ["UPF","1",n,ree,k,p,c,f,d,h,r]
  let day ← PersonalIntake.parse (String.intercalate "\t" parts)
  let meal ← match day.food with
    | none => do
      guard (s == "NA" && day.rating.isNone)
      pure none
    | some food => do
      let sodium ← MealHistory.scalar s
      guard (sodium ≥ 0 && food.carb + food.protein ≤ 1.00001)
      pure (some (PersonalMass.FoodDay.mk food.kcal (food.kcal*food.carb/4) sodium))
  return ⟨weight,day,meal⟩

def morning (model : PersonalTrajectory.Model) (b : PersonalMass.Baseline)
    (log : Array Day) : Option PersonalTrajectory.Morning := do
  guard (log.size ≥ 4 && log.size ≤ 13 && b.fatKg > 0 && b.restingKcal > 0)
  let base := (← log[0]?).weight
  guard (b.fatKg < base && log.all (·.log.ree == b.restingKcal))
  let frames ← PersonalIntake.frames (log.map Day.log)
  let mut state : PersonalTrajectory.State := {}
  for h : i in [:log.size] do
    let d := log[i]
    let c := (← frames[i]?).context
    let m ← PersonalTrajectory.begin model b state c (d.weight-base)
    if i+1 == log.size then
      guard d.meal.isNone
      return m
    guard d.meal.isSome
    state ← PersonalTrajectory.finish model b m c d.meal
  none

def invalid (file : String) : IO UInt32 := do
  IO.eprintln s!"{file}: expected a single contiguous 4–13 day record with only the final day pending. See examples/synthetic-days.tsv."
  return 2

def run (ree fat file : String) : IO UInt32 := do
  let coefs ← NutriForm.Paths.data "curated/studies/personal-days.tsv"
  unless ← System.FilePath.pathExists coefs do
    IO.eprintln s!"{coefs}: missing packaged daily models. Check NUTRIFORM_DATA_ROOT."
    return 2
  unless ← System.FilePath.pathExists file do
    IO.eprintln s!"{file}: missing local daily history"
    return 2
  let read := fun p => do
    return ((← IO.FS.readFile p).trimAscii.toString.splitOn "\n").map (·.trimAscii.toString)
  let [a,b] ← read coefs | do
    IO.eprintln s!"{coefs}: expected a UPF model on line 1 and an LCLF model on line 2"
    return 1
  let some upf := parseModel "UPF" a | do IO.eprintln s!"{coefs}:1: invalid UPF daily coefficients"; return 1
  let some lclf := parseModel "LCLF" b | do IO.eprintln s!"{coefs}:2: invalid LCLF daily coefficients"; return 1
  let some k := MealHistory.scalar ree | do
    IO.eprintln s!"Invalid RESTING_KCAL '{ree}'. Use a finite number."
    return 2
  let some f := MealHistory.scalar fat | do
    IO.eprintln s!"Invalid FAT_KG '{fat}'. Use a finite number."
    return 2
  let lines ← read file
  unless lines.head? == some header do
    IO.eprintln s!"{file}:1: unexpected daily history columns"
    return 2
  let mut days := #[]
  for line in lines.drop 1 do
    let some day := parseDay ree line | do
      IO.eprintln s!"{file}:{days.size+2}: invalid daily record. Check day, weight, energy, nutrient and appetite fields."
      return 2
    days := days.push day
  let some first := days[0]? | return ← invalid file
  let some last := days.back? | return ← invalid file
  unless k > 0 && f > 0 && f < first.weight do
    IO.eprintln s!"{file}: baseline resting energy and fat mass must be positive, with fat mass below the first recorded weight."
    return 2
  let base := PersonalMass.Baseline.mk k f
  for (name,model) in [("UPF",upf),("LCLF",lclf)] do
    let some current := morning model base days | do
      IO.eprintln s!"{file}: the {name} model could not replay this daily record. Expected 4–13 contiguous days with only the final day pending."
      return 2
    IO.println s!"Fit on {name}. Current-day intake forecast {current.energy.personalRating} kcal. Earlier diet mean {current.history.kcal} kcal."
    for n in [1,3,7] do
      if days.size+n ≤ 14 then
        let delta := fun plan =>
          (PersonalMass.forecast model.weight base current.current.body
            (List.replicate n plan)).scaleKg - (last.weight-first.weight)
        IO.println s!"{n} day scale change in kg. Previous diet mean {delta current.history}, repeated forecast {delta current.personal}."
  IO.println "These scenarios are not intake targets. The previous diet mean was the stronger input in the two trial tests."
  return 0

end CLI.PersonalDays
