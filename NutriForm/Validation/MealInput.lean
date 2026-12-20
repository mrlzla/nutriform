module
public import NutriForm.Validation.PersonalTransfer

@[expose] public section
namespace NutriForm.Validation.MealInput
open PersonalGlucose PersonalTransfer

def header := "minute\tpre\ttrend\tcarbs\tclock\tactivity\tsleep\tbolus\tchange\tpeak"

structure History where
  x : Input
  y : Option Outcome
  deriving Inhabited

def parse (line : String) : Except String History := do
  if line.trimAscii.isEmpty then throw "blank meal row"
  let [m,a,b,c,t,u,v,w,y,z] := line.splitOn "\t" | throw "expected 10 tab-separated fields"
  let some minute := m.toNat? | throw "invalid elapsed minute"
  let some clock := t.toNat? | throw "invalid clock minute"
  let some [pre,trend,carbs] := [a,b,c].mapM MealHistory.scalar | throw "invalid pre, trend or carbs"
  let some [active,sleep,bolus] := [u,v,w].mapM optional | throw "invalid activity, sleep or bolus"
  let x := Input.mk minute pre trend carbs clock active sleep bolus
  unless carbs > 0 && carbs ≤ 1300 do throw "carbs outside supported range (0, 1300] g"
  unless x.valid do throw "check glucose (pre and pre − trend in (0, 600] mg/dL), clock, activity, sleep and bolus"
  if y == "NA" && z == "NA" then return ⟨x,none⟩
  let some [meanRise,peakRise] := [y,z].mapM MealHistory.scalar | throw "supply both change and peak or two NA fields"
  let outcome := Outcome.mk meanRise peakRise
  unless outcome.validFor x do
    throw "peak must be at least change and both resulting glucose levels must be in (0, 600] mg/dL"
  return ⟨x,some outcome⟩

/-- Keep interior blank rows and field boundaries for accurate diagnostics. -/
def read (path : String) : IO (Option (Array History)) := do
  let mut lines ← IO.FS.lines path
  while lines.back?.any (fun s => s.trimAscii.isEmpty) do
    lines := lines.pop
  unless lines[0]? == some header do
    IO.eprintln s!"{path}:1: expected TSV columns {header}"
    return none
  if lines.size < 2 then
    IO.eprintln s!"{path}:2: missing pending meal"
    return none
  let mut records : Array History := #[]
  for i in [1:lines.size] do
    let atLine := s!"{path}:{i+1}:"
    let row ← match parse lines[i]! with
      | .error msg => do IO.eprintln s!"{atLine} {msg}"; return none
      | .ok r => pure r
    if let some prev := records.back? then
      if row.x.minute ≤ prev.x.minute then
        IO.eprintln s!"{atLine} elapsed minutes must increase in chronological order"
        return none
      if row.x.minute < prev.x.minute + 120 then
        IO.eprintln s!"{atLine} meals must be at least 120 minutes apart"
        return none
    if row.y.isNone != (i+1 == lines.size) then
      IO.eprintln s!"{atLine} only the final meal must have NA for both outcomes"
      return none
    if row.x.carbs > 250 then IO.eprintln s!"{atLine} unusually high carbohydrate amount, check units"
    records := records.push row
  return some records

end NutriForm.Validation.MealInput
