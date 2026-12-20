module
public import NutriForm.Validation.InterventionIR

/-! Apparent net fat gain constrains, but cannot identify, adipose capacity.
    Test a nonnegative extra response above a source-fitted gain-rate threshold. -/
@[expose] public section
namespace NutriForm.Validation.ExpansionIR
open InterventionIR
open MealHistory (mean)

/-- g net DXA fat gain per kg starting fat per day. This is measured in the
    first period, before any of the scored outcomes. -/
def rate (r : Record) : Float :=
  let days : Float := if r.study == "Bath" then 28 else 14
  1000 * r.x.fatDelta / (days * r.x.fat)

def signal (r : Record) (threshold : Float) : Float := max 0.0 (rate r - threshold)

structure Candidate where
  threshold : Float
  slope : Float
  loss : Float
  active : Nat
  deriving Inhabited

def grid : List Float := [0,0.5,1,2,3,4,6]

/-- Retain the diet model unchanged. Test a monotonic additional increase
    in the outcome as a function of prior excess net fat gain. -/
def profile (src : Array Record) (held : String) (t : Target) :
    Option (VascularRisk.Vec × List Candidate) := do
  let b ← fit src held .diet t 10
  let residual ← src.mapM fun r => do
    let pred ← predict .diet t b r.x
    return Float.log (t.observed r / pred)
  let w := src.map fun r => 1.0 / Float.ofNat (src.countP (·.study == r.study))
  let scores := grid.map fun k =>
    let z := src.map (signal · k)
    let wz := w.zipWith (· * ·) z
    let slope := max 0.0 ((wz.zipWith (· * ·) residual).sum /
      ((wz.zipWith (· * ·) z).sum + 1.0))
    let error := z.zipWith (fun a y => y-a*slope) residual
    let cost := (w.zipWith (fun weight e => weight*e*e) error).sum + slope*slope
    Candidate.mk k slope cost (z.countP (· > 0))
  return (b,scores)

def report (data : Array Record) : Option (Array String) := do
  let mut out := #["test,target,train_n,test_n,threshold_g_per_kg_day,slope,active_train,active_test,penalized_loss,selected,diet_mae,threshold_mae,gain,se"]
  for held in studies do
    let train := data.filter (·.study != held)
    let test := data.filter (·.study == held)
    guard (test.size > 1)
    for t in targets do
      let (b,scores) ← profile train held t
      let first :: others := scores | none
      let best := others.foldl (fun x y => if y.loss < x.loss then y else x) first
      let pred ← test.mapM fun r => predict .diet t b r.x
      let base := test.zipWith (fun r y => (t.observed r-y).abs) pred
      for s in scores do
        let z := test.map (signal · s.threshold)
        let adjusted := z.zipWith (fun a p => p * Float.exp (a*s.slope)) pred
        let errors := test.zipWith (fun r y => (t.observed r-y).abs) adjusted
        let gain := base.zipWith (· - ·) errors
        let label := s!"{held},{t.label},{train.size},{test.size},{s.threshold},{s.slope},{s.active},{z.countP (· > 0)}"
        let loss := s!"{s.loss},{best.threshold == s.threshold},{mean base},{mean errors},{mean gain},{se gain}"
        out := out.push s!"{label},{loss}"
  return out

def run : IO UInt32 := do
  let some rows ← load | return 2
  let some lines := report rows | do
    IO.eprintln "Expansion threshold fitting failed. Check training contrasts and at least two participants per held-out study."
    return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.ExpansionIR
