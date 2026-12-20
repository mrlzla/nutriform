module
public import NutriForm.CLI.FeedingPanel
public import NutriForm.CLI.UPF
public import NutriForm.Validation.FluidPanel
public import NutriForm.Validation.GenotypeTransfer
public import NutriForm.Validation.TrainingResponse
public import NutriForm.Validation.IntegratedAppetite

@[expose] public section
namespace CLI.LongitudinalPanel
open NutriForm.Validation

def help := "nutriform diet validate longitudinal-panel [csv|rows|feeding|fluid|genotype|exercise|exercise-csv|appetite]\n" ++
  "nutriform diet compartments DAYS MAINTENANCE_KCAL BASE_CARB_G BASE_SODIUM_MG FAT_KG DAILY_KCAL CARB_G SODIUM_MG"

def pooled : Thunk (Option (List Benchmark.Suite)) := Thunk.mk fun _ => do
  let all := (← FluidComposition.suites.get) ++ (← IntegratedAppetite.suites)
  guard (all.all Benchmark.Suite.valid)
  return all

open IntegratedAppetite in
def controls : Option (List String) := do
  let mut out := ["input,hunger_mae_mm,buffet_mae_kcal"]
  for (label,m) in [("gastric",Inputs.gastric),("hormonal",.hormonal),("joint",.joint)] do
    let (a,b) ← ablation m
    out := out ++ [s!"{label},{CLI.UPF.fmt a.model},{CLI.UPF.fmt b.model}"]
  let (actual,calories) ← intakeComparators
  return out ++ [s!"measured_hunger,,{CLI.UPF.fmt actual.model}",s!"preload_energy,,{CLI.UPF.fmt calories.model}"]

def run (args : List String) : IO UInt32 := do
  match args with
  | ["feeding"] => return ← CLI.FeedingPanel.run
  | ["fluid"] =>
    let some data ← CLI.FeedingPanel.loadPanel | return 2
    let some lines := FluidPanel.report data | do
      IO.eprintln "Cannot compare sodium, carbohydrate and tissue changes across the feeding periods."
      return 1
    for line in lines do IO.println line
  | ["genotype"] =>
    let some lines := GenotypeTransfer.csv | do
      IO.eprintln "Cannot score the genotype transfer fits across studies."
      return 1
    for line in lines do IO.println line
  | ["exercise"] => for line in TrainingResponse.summaryLines do IO.println line
  | ["exercise-csv"] => IO.print TrainingResponse.reportCsv
  | ["appetite"] =>
    let some lines := controls | do
      IO.eprintln "Cannot score the appetite comparisons for the controlled feeding arms."
      return 1
    for line in lines do IO.println line
  | [] | ["csv"] | ["rows"] =>
    let some all := pooled.get | do
      IO.eprintln "Cannot assemble the longitudinal feeding, exercise and appetite benchmarks."
      return 1
    return ← CLI.UPF.render all args false
  | _ => do IO.eprintln help; return 2
  return 0

def invalid : IO UInt32 := do IO.eprintln help; return 2

open IR.Pathways (precise)
open FluidComposition in
def compartments (args : List String) : IO UInt32 := do
  let n :: inputs := args | return ← invalid
  let some days := n.toNat? | return ← invalid
  let some [k,c,s,f,a,h,z] := inputs.mapM parseRat | return ← invalid
  unless days ≥ 1 && days ≤ 182 && k > 0 && c > 0 && s ≥ 0 && f > 0 &&
    a > 0 && h ≥ 0 && z ≥ 0 && 4*h ≤ a && 4*c ≤ k do return ← invalid
  let b := Baseline.mk k c s f
  let x := project b ⟨a,h,z⟩ days
  let mass := x.massChange b
  IO.println "Experimental changes from a rested starting state, in kg."
  IO.println s!"Scale {precise mass.weightKg}, fat {precise mass.fatKg}, hydrated lean tissue {precise x.leanTissueChangeKg}"
  IO.println s!"Glycogen {precise x.glycogenChangeKg}, associated water {precise x.glycogenWaterChangeKg}, extracellular water {precise x.extracellularWaterChangeKg}"
  IO.println s!"Stored energy change {precise (x.storedEnergy b)} kcal. Fluid and tissue estimates are model components."
  return 0

end CLI.LongitudinalPanel
