module
public import NutriForm.Insulin.WholeDiet
public import NutriForm.Validation.AdiposeProofs
public import NutriForm.Validation.ProteinProofs
public import NutriForm.Validation.KetonesProofs
public import NutriForm.Validation.CholesterolProofs
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

public section
namespace NutriForm.Insulin.WholeDiet

theorem protein_budget {p : Scenario} {s : State} {d : Diet} {n : Protein.State}
    (h : process p s d = some n) :
    25*(n.gut+n.body) + 25*(n.excreted-s.nitrogen.excreted) =
      25*(s.nitrogen.gut+s.nitrogen.body) + d.macros.protein := by
  simp only [process,Protein.step] at h
  split at h
  · cases h
    simp only [Protein.State.body,Protein.nitrogenGrams]
    ring
  · contradiction

theorem substrate_budget (p : Scenario) (s : State) (d : Diet) (n : Protein.State) :
    let r := route p s d n
    (remaining p d r).net + r.pools.ketonesKcal + r.ketoneExcretionKcal =
      d.macros.carbohydrate + 9*d.macros.fat/4 - p.demandDaily/4 +
      25*(n.excreted-s.nitrogen.excreted) + s.ketoneEnergy := by
  let f := 9*d.macros.fat/4
  let aa := 25*(n.excreted-s.nitrogen.excreted)
  let ket := f*p.fatToKetones
  have h := Ketones.step_energy_conserved ⟨f,aa,s.ketoneEnergy,0⟩
    ⟨ket,aa*p.aminoToGlucose,1,1,(s.ketoneEnergy+ket)*p.ketoneUse,0⟩
  change (route p s d n).pools.total + (route p s d n).ketoneOxidationKcal +
    (route p s d n).ketoneExcretionKcal + (route p s d n).conversionLossKcal =
    f + aa + s.ketoneEnergy + 0 at h
  simp only [remaining,Dynamics.Input.net,Dynamics.Input.fat,Ketones.Pools.total,f,aa] at h ⊢
  linarith only [h]

theorem balance {p : Scenario} {s : State} {d : Diet} {out : Frame}
    (ok : step p s d = some out) :
    out.state.total + out.routed.ketoneExcretionKcal =
      s.total + (d.macros.energy-p.demandDaily)/4 := by
  unfold step at ok
  simp only [Option.bind_eq_bind,Option.bind_eq_some_iff] at ok
  obtain ⟨_,_,n,hn,a,ha,he⟩ := ok
  injection he with eq
  subst out
  simp only [State.total,Macros.Intake.energy]
  rw [Adipose.step_balance ha]
  linarith only [protein_budget hn,substrate_budget p s d n]

end NutriForm.Insulin.WholeDiet
