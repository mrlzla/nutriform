module
public import Std

@[expose] public section
namespace NutriForm.Validation.StudyRegistry

/-- Check the named columns and preserve row order for report iteration. -/
def read (name text : String) (columns : List String) (parse : List String → Option α) :
    Except String (List α) := do
  let lines := (text.splitOn "\n").map fun line =>
    if line.endsWith "\r" then (line.dropEnd 1).toString else line
  let lines := if lines.getLast? == some "" then lines.dropLast else lines
  let header :: rows := lines | throw s!"{name}: expected a TSV header"
  unless header.splitOn "\t" == columns do
    throw s!"{name}:1: expected TSV columns {String.intercalate "\t" columns}"
  if rows.isEmpty then throw s!"{name}: expected at least one data row"
  rows.zipIdx.mapM fun (row, index) => do
    let fields := row.splitOn "\t"
    unless fields.length == columns.length do throw s!"{name}:{index + 2}: wrong number of columns"
    let some value := parse fields | throw s!"{name}:{index + 2}: invalid field value"
    return value

def unique [BEq β] (rows : List α) (key : α → β) : Bool :=
  (rows.map key).eraseDups.length == rows.length

def token (s : String) : Bool :=
  !s.isEmpty && s.toList.all fun c => c.toNat < 128 && (c.isAlphanum || c == '_' || c == '-')

def flag (s : String) : Option Bool :=
  if s == "0" then some false else if s == "1" then some true else none

def validateGroups [BEq β] [Repr β] (name : String) (rows : Array α)
    (key : α → β) (groups : List (β × Nat)) : Except String Unit := do
  for (identity, expected) in groups do
    let count := rows.countP (fun row => key row == identity)
    unless count == expected do
      throw s!"{name}: {repr identity}: expected {expected} records, found {count}"
  for row in rows do
    unless groups.any (fun group => group.1 == key row) do
      throw s!"{name}: unregistered group {repr (key row)}"

end NutriForm.Validation.StudyRegistry
