module
public import NutriForm.Validation.SerialPlaque
public import NutriForm.CLI.Pathways

@[expose] public section
namespace CLI.SerialPlaque
open NutriForm.Validation.SerialPlaque
open IR.Pathways (precise)

def help := "nutriform diet validate serial-plaque [csv|inputs]"

structure Panel where
  name : String
  endpoint : Endpoint
  pool : List Arm := earlier
  held : Option (List Arm) := some excluded
  penalty : Rat := 1
  withCap : Bool := false

def panels : List Panel := Id.run do
  let mut ps : List Panel := []
  for e in [Endpoint.pav,.cap,.arc,.nirs] do
    ps := ps ++ [{name := "excluded", endpoint := e},
      {name := "rotation", endpoint := e, pool := allArms, held := none}]
    if e != .nirs then
      ps := ps ++ [{name := "ridge0.1", endpoint := e, penalty := 1/10},
        {name := "ridge10", endpoint := e, penalty := 10}]
  return ps ++ [
    {name := "omitFocal", endpoint := .pav, pool := earlier.filter (·.study != "JAPAN-ACS")},
    {name := "meanOnly", endpoint := .pav, pool := earlier.filter fun a =>
      !["SATURN","PRECISE-IVUS"].contains a.study},
    {name := "optimal", endpoint := .pav, pool := allArms, held := some optimal},
    {name := "capToPAV", endpoint := .pav, pool := allArms, held := none, withCap := true}]

def Panel.rules (p : Panel) : List Rule :=
  if p.withCap then [.mean,.initialBoth,.initialCap,.serial,.plusCap]
  else [.mean,.image,.initialLDL,.initialBoth,.ldl,.achieved,.serial]

def Panel.evaluate (p : Panel) (r : Rule) : Option (List Prediction) := do
  let a := eligible p.pool p.endpoint p.withCap
  match p.held with
  | none => rotate p.endpoint r a p.penalty
  | some b => splitScore p.endpoint r a (eligible b p.endpoint p.withCap) p.penalty

def printInputs : IO Unit := do
  IO.println "study,group,years,years_exact,apo0,apo1,ldl0,ldl1,endpoint,initial,change"
  for a in allArms ++ optimal do
    let l := a.lipids
    for s in a.scans do
      let numbers := [precise a.years,toString a.years] ++ [l.apo0,l.apo1,l.ldl0,l.ldl1].map precise
      IO.println (String.intercalate "," ([a.study,a.group] ++ numbers ++
        [s.endpoint.label,precise s.initial,precise s.change]))

def run (args : List String) : IO UInt32 := do
  if args == ["inputs"] then
    printInputs
    return 0
  let csv := args == ["csv"]
  if !csv && !args.isEmpty then
    IO.eprintln help
    return 2
  if csv then
    IO.println "panel,endpoint,rule,study,group,observed,predicted,absolute_error,study_weighted_mae"
  else
    IO.println "Arm-summary and between-arm contrast MAE. Equal study weights. Lower is better within each line."
    IO.println "start uses baseline lipids. serial and addAchievedB condition on treatment-period assays."
  for p in panels do
    let mut line := s!"{p.name} {p.endpoint.label}"
    for r in p.rules do
      let some scores := p.evaluate r | do
        IO.eprintln s!"Cannot score {p.name} {p.endpoint.label} {r.label}"
        return 1
      let err := precise (mae scores)
      if csv then
        for s in scores do
          IO.println (String.intercalate "," [p.name,p.endpoint.label,r.label,s.study,s.group,
            precise s.observed,precise s.predicted,precise (s.predicted-s.observed).abs,err])
      else
        if r == .mean then line := line ++ s!" ({(studyErrors scores).length} held out)"
        line := line ++ s!" | {r.label} {err}"
    unless csv do IO.println line
  for rotateAll in [false,true] do
    let name := if rotateAll then "contrastRotation" else "contrastExcluded"
    let mut line := name ++ " PAV-pp"
    for r in [GapRule.ldl,.achieved,.serial,.time] do
      let some scores := gapScores r rotateAll | do
        IO.eprintln s!"Cannot score the {r.label} PAV contrast for {name}."
        return 1
      let err := precise (mae scores)
      if csv then
        for s in scores do
          IO.println (String.intercalate "," [name,"PAV-pp",r.label,s.study,s.group,
            precise s.observed,precise s.predicted,precise (s.predicted-s.observed).abs,err])
      else
        line := line ++ s!" | {r.label} {err}"
    unless csv do IO.println line
  unless csv do
    IO.println "Only one training arm for the fixed NIRS test. No lipid slope can be identified there."
    IO.println "Retrospective study-level summaries. Some imaging and biomarker populations differ."
  return 0

end CLI.SerialPlaque
