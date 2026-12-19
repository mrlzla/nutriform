module
public import NutriForm.Insulin.Matrix

/-! Exploratory marker transfer after inspecting the liquid-curve miss.
This is separate from the primary matrix model. It does not estimate an
isolated causal effect of hesperidin or pressure treatment. -/
@[expose] public section
namespace NutriForm.Validation.Flavanone
open Insulin.Matrix

/-- Kerimi Study 3. Fortified diluted orange juice vs sugar/acid control.
Nominal hesperidin concentration in mmol/L, volume in mL, glucose peak in mg/dL. -/
def concentration : Rat := 1/2
def volume : Rat := 200
def peak : Rat := -1/2 * (180156/10000)
def mgPerMmol : Rat := 6106/10

def byConcentration (mg ml : Rat) : Option Rat := do
  guard (0 ≤ mg ∧ 0 < ml)
  return peak * (1000*mg / (mgPerMmol * ml)) / concentration

def byAmount (mg : Rat) := peak * mg / (concentration * mgPerMmol * volume/1000)

/-- García-Conesa et al., Tables 2 and 4, two contrasts sharing the same
0% comparator. The products differ in other constituents as well. -/
structure Check where
  label : String
  mg : Rat
  ml : Rat
  observed : Rat
  deriving Repr

def checks : List Check :=
  [⟨"50% juice",6701/100,300,(1193-1216)/10⟩,
   ⟨"100% juice",1224/10,300,hppHoldout.observed⟩]

def mae (f : Check → Option Rat) : Option Rat := do
  let errors ← checks.mapM fun x => do
    let pred ← f x
    return (pred - x.observed).abs
  return errors.sum / errors.length

end NutriForm.Validation.Flavanone
