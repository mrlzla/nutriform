module
public import NutriForm.CLI.Artery
public import NutriForm.Validation.CalciumKinetics
public import NutriForm.Validation.TracerKinetics
public import NutriForm.Validation.TissueKinetics
public import NutriForm.Validation.LesionTransitions

@[expose] public section
namespace CLI.Kinetics
open NutriForm.Validation
open CLI.Artery (loadTable readCT checked)

def calcium : IO (List String) := do
  let noctx ← loadTable "noctx" readCT
  let gong ← loadTable "gong" readCT
  let mo3 ← loadTable "month3" readCT
  let mo6 ← loadTable "month6" readCT
  let yr2 ← loadTable "year2" readCT
  let yr3 ← loadTable "year3" readCT
  let mut out := ["One-year training only. Native-unit MAE for each independent CT transfer."]
  for volume in [true,false] do
    let takeCT := fun (x : Artery.CT × Artery.CT) => if volume then x.1 else x.2
    let suffix := if volume then " volume" else " Agatston"
    for positive in [false,true] do
      let takeRows := fun (xs : Array (Artery.CT × Artery.CT)) =>
        (xs.map takeCT).filter fun c => !positive || c.start > 0
      let label := suffix ++ if positive then " positive-only" else " all"
      let toG := [CalciumKinetics.Check.mk 0.25 (takeRows mo3),⟨0.5,takeRows mo6⟩,⟨1,takeRows gong⟩]
      let toN := [CalciumKinetics.Check.mk 1 (takeRows noctx),⟨2,takeRows yr2⟩,⟨3,takeRows yr3⟩]
      out := out ++ (← checked (CalciumKinetics.transfer ("NOCTx->Gong" ++ label)
        (takeRows noctx) toG) label)
      out := out ++ (← checked (CalciumKinetics.transfer ("Gong->NOCTx" ++ label)
        (takeRows gong) toN) label)
  return out

def help := "nutriform diet validate kinetics [calcium|turnover|tissue|lesions]"

def report (args : List String) : IO UInt32 := do
  try
    let rows ← match args with
      | ["lesions"] => checked (LesionTransitions.report (← loadTable "lesions" CLI.Artery.readLesion)) "lesions"
      | ["tissue"] => checked TissueKinetics.report.get "tissue"
      | ["turnover"] => checked TracerKinetics.report "turnover"
      | ["calcium"] => calcium
      | _ => do IO.eprintln help; return 2
    for s in rows do IO.println s
    return 0
  catch err =>
    IO.eprintln err
    return 1

end CLI.Kinetics
