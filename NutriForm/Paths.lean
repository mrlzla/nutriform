module

/-! Resolve application resources without changing the caller's working directory. -/
@[expose] public section
namespace NutriForm.Paths

def root : IO System.FilePath := do
  if let some dir ← IO.getEnv "NUTRIFORM_DATA_ROOT" then
    if dir.isEmpty then throw (IO.userError "NUTRIFORM_DATA_ROOT is empty")
    return dir
  if let some bin := (← IO.appPath).parent then
    if let some repo := bin.parent >>= (·.parent) >>= (·.parent) then
      if bin == repo / ".lake" / "build" / "bin" then return repo / "data"
  return (← IO.currentDir) / "data"

def data (name : String) : IO String := do
  return ((← root) / name).toString

def reports : IO System.FilePath := do
  if let some dir ← IO.getEnv "NUTRIFORM_REPORT_DIR" then
    if dir.isEmpty then throw (IO.userError "NUTRIFORM_REPORT_DIR is empty")
    return dir
  return (← root) / "build" / "reports"

def writeReport (name contents : String) : IO Unit := do
  let dir ← reports
  IO.FS.createDirAll dir
  IO.FS.writeFile (dir / name) contents
  IO.eprintln s!"Wrote {dir / name}"

end NutriForm.Paths
