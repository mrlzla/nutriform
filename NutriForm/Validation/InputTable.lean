module
public import Std

/-! Fail before fitting a partial panel. Preserve the original line numbers
    and avoid copying participant measurements into logs. -/
public section
namespace NutriForm.Validation.InputTable

def read {α : Type} (path : System.FilePath) (header : String)
    (parse : String → Option α) (hint : String) : IO (Option (Array α)) := do
  let mut lines ← IO.FS.lines path
  while lines.back?.any (fun row => row.trimAscii.isEmpty) do
    lines := lines.pop
  unless lines[0]? == some header do
    IO.eprintln s!"{path}:1: expected TSV header {header}"
    return none
  if lines.size < 2 then
    IO.eprintln s!"{path}:2: expected at least one observation"
    return none
  let mut rows := #[]
  for i in [1:lines.size] do
    let row := lines[i]!
    let some r := parse row | do
      let width := (header.splitOn "\t").length
      let actual := (row.splitOn "\t").length
      let reason := if row.trimAscii.isEmpty then "blank row"
        else if actual != width then s!"expected {width} fields, found {actual}"
        else hint
      IO.eprintln s!"{path}:{i+1}: {reason}"
      return none
    rows := rows.push r
  return some rows

end NutriForm.Validation.InputTable
