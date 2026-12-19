module
public import NutriForm.Validation.Benchmark
public import NutriForm.Validation.DiabetesLong

/-! FTO interaction with treatment on change in body weight. Aggregate
    leave-one-trial-out estimates from Livingstone et al., BMJ 2016, Fig. 2.
    Never fill in missing participant genotypes from demographics. -/
@[expose] public section
namespace NutriForm.Validation.GenotypeTransfer

structure Contrast where
  study : String
  kg : Rat
  lo : Rat
  hi : Rat
  deriving Repr

def trials : List Contrast := [
  ⟨"DPP",-0.32,-0.90,0.26⟩,⟨"DREW",-0.39,-2.21,1.43⟩,
  ⟨"Finnish DPS",0.31,-1.78,2.40⟩,⟨"Food4Me",-0.32,-1.12,0.48⟩,
  ⟨"Look AHEAD",0.41,-0.17,0.99⟩,⟨"NUGENOB",-0.08,-0.92,0.76⟩,
  ⟨"POUNDS LOST",-0.36,-2.06,1.34⟩,⟨"PREDIMED",0.05,-0.85,0.95⟩]

/-- Inverse squared width of each reported normal 95% interval is
    proportional to inverse variance. Use only other trials' widths. -/
def estimate (xs : List Contrast) (excluded : String) : Option Rat := do
  let train := xs.filter (·.study != excluded)
  guard (!train.isEmpty && train.all fun r => r.lo < r.hi && r.lo ≤ r.kg && r.kg ≤ r.hi)
  let weight := fun (r : Contrast) => 1 / (r.hi-r.lo)^2
  return (train.map fun r => r.kg*weight r).sum / (train.map weight).sum

def interaction (perAllele : Rat) (measuredCopies : Option Nat) : Option Rat := do
  let n ← measuredCopies
  guard (n ≤ 2)
  return perAllele*n

def rows : Option (List Benchmark.Row) := trials.mapM fun t => do
  let y ← estimate trials t.study
  return ⟨t.study,"kg per allele interaction",t.kg,0,y,y,y⟩

def csv : Option (List String) := do
  let fmt := DiabetesLong.decimal 6
  let values := (← rows).zipWith (fun r t =>
    String.intercalate "," (r.study :: [r.observed,t.lo,t.hi,r.predicted,r.baseError,r.error].map fmt)) trials
  return "excluded,observed_kg_per_allele,low,high,predicted,zero_error,model_error" :: values

#guard (interaction 1 none).isNone
#guard interaction (-0.15) (some 2) == some (-0.3)
#guard (interaction 1 (some 3)).isNone
#guard estimate [⟨"X",500,490,510⟩,⟨"Y",1,0,2⟩] "X" == some 1

end NutriForm.Validation.GenotypeTransfer
