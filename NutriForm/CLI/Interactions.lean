module
public import NutriForm.CLI.Pathways
public import NutriForm.Validation.RecipeAudit
public import NutriForm.Validation.OrangeInteraction
public import NutriForm.Validation.FiberInteraction
public import NutriForm.Validation.HFCSInteraction

@[expose] public section
namespace CLI.IR.InteractionReport
open NutriForm.Validation NutriForm.Insulin.Drinks Interactions Pathways

def usage := "nutriform ir validate interactions [matsuda|orange|fiber|hfcs|recipes|csv]"

def fits : Option (List Fit) := models.mapM fun m => fit m train

def matsuda : Option String := do
  let bs ← fits
  let product ← fit .product train
  let amplitude ← sensitivity .product (·.coeff.getLast!)
  let gapShift ← sensitivity .product (·.contrast)
  let (armWins,gapWins) ← roundingWins
  let lines := bs.map fun b =>
    let vals := [b.sse train, b.predict (orange false), b.predict (exposure .sucrose),
      b.contrast, b.mae, (b.contrast - Pilot.contrast).abs, b.contrast true, b.mae true]
    b.model.name ++ " | " ++ String.intercalate " | " (vals.map precise)
  return String.intercalate "\n" ([
    "Two-week Matsuda change. Seven distinct Davis arms fitted, Price pilot excluded.",
    s!"Pilot OJ {precise Pilot.orangeMatsuda}, sucrose {precise Pilot.sucroseMatsuda}, OJ minus sucrose {precise Pilot.contrast}, between-group p = {fmt Pilot.betweenP}.",
    "Model | train SSE | OJ | sucrose | gap | arm MAE | gap error | gap* | MAE*"
    ] ++ lines ++ [
    "* Count OJ oligosaccharides as glucose. The primary analysis leaves them separate.",
    s!"G×F coefficient {precise product.coeff.getLast!}. Rounding alone can shift it by ±{precise amplitude} and its predicted gap by ±{precise gapShift}.",
    s!"G×F beats additive on arm MAE in {armWins}/{roundingCases.length} rounding corners and on gap error in {gapWins}/{roundingCases.length}.",
    "The full quadratic design is singular. Equally fitting surfaces can reverse the primary gap."])

structure Result where
  suite : String
  study : String
  endpoint : String
  unit : String
  arm : String
  model : String
  observed : Rat
  predicted : Rat
  deriving Repr

def Result.csv (r : Result) : String :=
  String.intercalate "," [r.suite, r.study, r.endpoint, r.unit, r.arm, r.model,
    precise r.observed, precise r.predicted, precise (r.predicted - r.observed).abs]

def matsudaRows (bs : List Fit) : List Result :=
  bs.flatMap fun b => [false,true].flatMap fun oligos =>
    let label := if oligos then "matsuda_glucose_oligos" else "matsuda"
    let row := Result.mk label "Price" "change" "index"
    [row "OJ" b.model.name Pilot.orangeMatsuda (b.predict (orange oligos)),
     row "sucrose" b.model.name Pilot.sucroseMatsuda (b.predict (exposure .sucrose)),
     Result.mk label "Price" "change_difference" "index" "OJ-sucrose" b.model.name
       Pilot.contrast (b.contrast oligos)]

open OrangeInteraction in
def orangeRows : List Result :=
  holdout.flatMap fun r => OrangeInteraction.models.map fun (name,b) =>
    ⟨"orange","Garcia-Conesa","peak_difference","mg/dL",r.label,name,r.observed,predict b r⟩

open FiberInteraction in
def fiberRows : List Result :=
  let juice := juiceHoldouts.flatMap fun s =>
    [(Endpoint.peak,"peak_difference","mg/dL"),(.area2h,"iauc120_difference","mg_min/dL")].flatMap
      fun (e,label,u) =>
        [("zero",0),("additive",s.forecast e 0),("proportional",s.forecast e 1)].map fun (name,p) =>
          Result.mk "fiber" s.name label u "pomace" name (s.glucose.contrast e) p
  let meal := [chenLow,chenHigh].flatMap fun a =>
    (["additive","beverage","breakfast"].zip a.forecasts).map fun (name,p) =>
      Result.mk "meal" "Chen" "peak_difference" "mg/dL" (fmt a.addedPomaceFiberGrams ++ "g")
        name a.contrast p
  juice ++ meal

open HFCSInteraction in
def hfcsRows : List Result :=
  let b := fitInteraction yau
  [("Patterson",patterson (55/100)),("Le",le)].flatMap fun (study,h) =>
    [("pure_anchor",h.predict (fitAdditive yau)),
     ("additive",h.predict (fitAdditiveLeastSquares yau)),
     ("bilinear",h.predict b),("dose_linear",b.predictDoseLinear h.glucoseGrams h.fructoseGrams),
     ("separate",b.predictSeparate h.glucoseGrams h.fructoseGrams)].map
      fun (name,p) => ⟨"hfcs",study,"signed_iauc60","mmol_min/L","HFCS",name,h.observed,p⟩

def exportRows : Option (List Result) := do
  return matsudaRows (← fits) ++ orangeRows ++ fiberRows ++ hfcsRows

def main (args : List String) : IO UInt32 := do
  match args with
  | ["csv"] =>
    let some rs := exportRows | do
      IO.eprintln "Cannot export interaction results because the HFCS Matsuda models did not fit."
      return 1
    IO.println "suite,study,endpoint,unit,arm,model,observed,predicted,absolute_error"
    for r in rs do IO.println r.csv
  | ["orange"] => IO.println OrangeInteraction.summary
  | ["fiber"] => IO.println FiberInteraction.summary
  | ["hfcs"] => IO.println HFCSInteraction.summary
  | ["matsuda"] =>
    let some s := matsuda | do
      IO.eprintln "Cannot compare the HFCS training fits and held-out Matsuda contrasts."
      return 1
    IO.println s
  | [] | ["recipes"] =>
    let some profiles ← RecipeAudit.recipes | do
      IO.eprintln "Could not read the three trial recipes."
      return 1
    if args.isEmpty then
      let some s := matsuda | do
        IO.eprintln "Cannot compare the HFCS training fits and held-out Matsuda contrasts."
        return 1
      IO.println "Retrospective comparisons of study means. Keep endpoints and cohorts separate.\n"
      for report in [s,OrangeInteraction.summary,FiberInteraction.summary,HFCSInteraction.summary] do
        IO.println (report ++ "\n")
    IO.println (RecipeAudit.summary profiles)
  | _ =>
    IO.eprintln usage
    return 2
  return 0
end CLI.IR.InteractionReport
