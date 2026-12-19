module
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Benchmark

/-! Published multivariable-adjusted incident disease associations.
No mortality probabilities or causal slopes are derived from these ratios. -/
@[expose] public section
namespace NutriForm.Validation.ProcessingEvents
open Benchmark

structure Estimate where
  hr : Rat
  lo : Rat
  hi : Rat

structure Cohort where
  id : String
  cvd : Estimate
  chd : Estimate
  stroke : Estimate

/-- Mendoza et al., Table 2, Q5/Q1 of cumulative UPF calorie share. -/
def nhs : Cohort :=
  ⟨"NHS",⟨1.05,0.98,1.13⟩,⟨1.11,1.01,1.22⟩,⟨1.02,0.92,1.12⟩⟩
def nhs2 : Cohort :=
  ⟨"NHS II",⟨1.22,1.05,1.42⟩,⟨1.28,1.04,1.56⟩,⟨1.16,0.92,1.46⟩⟩
def hpfs : Cohort :=
  ⟨"HPFS",⟨1.15,1.07,1.24⟩,⟨1.19,1.09,1.30⟩,⟨1.04,0.90,1.21⟩⟩

def row (arm id : String) (ref observed : Estimate) : Row :=
  ⟨id,arm,observed.hr,1,ref.hr,ref.lo,ref.hi⟩

def usa (endpoint : String) (get : Cohort → Estimate) : Suite :=
  let make := fun (c : Cohort) => row "Q5 vs Q1" c.id (get nhs) (get c)
  ⟨"US " ++ endpoint,endpoint ++ " by UPF calorie share","HR","No association",
   "NHS adjusted HR",[make nhs],[make nhs2,make hpfs],
   "Disjoint cohorts in one publication. Training confidence limits vary the forecast. This scores associations only."⟩

/-- Separate paper. Published pooled US estimate is used only here.
Use the UK model 3 table, whose estimates differ slightly from the abstract. -/
def external (endpoint : String) (pooled uk : Estimate) : Suite :=
  ⟨"UK " ++ endpoint,endpoint ++ " by UPF calorie share","HR","No association",
   "Three-cohort pooled HR",[row "Q5 vs Q1" "NHS + NHS II + HPFS" pooled pooled],
   [row "Q4 vs Q1" "UK Biobank" pooled uk],
   "Extreme quintiles transferred to extreme quartiles. UK Table 2 model 3. Different dietary instruments and adjustment."⟩

def suites := [
  usa "CVD" Cohort.cvd, usa "CHD" Cohort.chd, usa "stroke" Cohort.stroke,
  external "CVD" ⟨1.11,1.06,1.16⟩ ⟨1.15,1.07,1.24⟩,
  external "CHD" ⟨1.16,1.09,1.24⟩ ⟨1.18,1.08,1.28⟩]

#guard suites.all Suite.valid
#guard (assess (usa "CVD" Cohort.cvd)).any (fun s => s.2.model == 0.135)

end NutriForm.Validation.ProcessingEvents
