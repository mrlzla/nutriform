module
public import NutriForm.Paths
public import NutriForm.Validation.ArteryTransfer
public import NutriForm.Numbers

@[expose] public section
namespace CLI.Artery
open NutriForm.Validation.Artery NutriForm.Insulin.Artery

def help := "nutriform diet validate artery [participants]\n" ++
  "nutriform diet artery YEARS=SUPPLY=INFLAMMATION=EROSION=COAGULABILITY ... (dimensionless drivers)"

def readNumbers (line : String) : Option (List Float) := do
  let values := (← (line.splitOn "\t").mapM parseRat).map NutriForm.Validation.Artery.number
  guard (values.all Float.isFinite)
  return values

def loadTable {α : Type} (file : String) (parse : List Float → Option α) : IO (Array α) := do
  let path := (← NutriForm.Paths.data s!"build/artery/{file}.tsv")
  unless ← System.FilePath.pathExists path do
    throw <| IO.userError s!"{path}: missing prepared artery data. Run python3 scripts/prepare_artery.py."
  let mut out := #[]
  for line in (← IO.FS.readFile path).trimAscii.toString.splitOn "\n" do
    let some r := (readNumbers line).bind parse | throw <| IO.userError s!"{path}:{out.size+1}: invalid artery observation. Check the expected numeric columns and value ranges."
    out := out.push r
  return out

def readCT (xs : List Float) : Option (CT × CT) := do
  let [a,b,c,d] := xs | none
  guard (validNumbers xs)
  return (⟨a,b⟩,⟨c,d⟩)

def bit (x : Float) := x == 0 || x == 1

def readLesion (xs : List Float) : Option Lesion := do
  let [id,l,a,c,m,i,r,t,e,b,f,n,j,s,u] := xs | none
  guard (validNumbers xs && id > 0 && id.floor == id && id ≤ 10000 &&
    a ≤ 360 && b ≤ 360 && [i,r,t,e,j,s,u].all bit)
  return ⟨id.toUInt64.toNat,l,a,c,m,i,r,t,e,b,f,n,j,s,u⟩

def readMarker (event : Bool) (xs : List Float) : Option Biomarker := do
  let [l,c,f,y] := xs | none
  guard (bit y && (if event then f > 0 else f.floor == f && f ≥ 0 && f < 5))
  return ⟨l,c,f,y⟩

def checked {α : Type} (x : Option α) (label : String) : IO α :=
  match x with
  | none => throw <| IO.userError s!"Cannot estimate {label}. Check input and model support."
  | some a => pure a

def participantReport : IO (List String) := do
  let n ← loadTable "noctx" readCT
  let g ← loadTable "gong" readCT
  let o ← loadTable "lesions" readLesion
  let events ← loadTable "events" (readMarker true)
  let extra ← loadTable "extra" (readMarker true)
  let mut out := ["One-year CT transfer. Gain = reference MAE minus mineral MAE."]
  for (label,a,b) in [("NOCTx to Gong",n,g),("Gong to NOCTx",g,n)] do
    for volume in [true,false] do
      let takeCT := fun (x : CT × CT) => if volume then x.1 else x.2
      let name := label ++ (if volume then " volume" else " Agatston")
      out := out ++ (← checked (ctReport name (a.map takeCT) (b.map takeCT)) name)
      out := out ++ (← checked (ctReport (name ++ " positive baseline")
        ((a.map takeCT).filter (·.start > 0)) ((b.map takeCT).filter (·.start > 0))) name)
  out := out ++ ["Other intervals. Rates fixed on all one-year training pairs from the other study."]
  for (file,train,years) in [("month3",n,0.25),("month6",n,0.5),("year2",g,2.0),("year3",g,3.0)] do
    let follow ← loadTable file readCT
    for volume in [true,false] do
      let takeCT := fun (x : CT × CT) => if volume then x.1 else x.2
      let name := file ++ (if volume then " volume" else " Agatston")
      out := out ++ (← checked (ctReport name (train.map takeCT) (follow.map takeCT) years) name)
  out := out ++ ["Okabe, six months. Exclude one person and all their lesions at a time."]
  for t in [Target.arc,.cap,.mineral,.immune,.rupture,.thrombus] do
    out := out ++ [← checked (lesionReport o t) t.label]
  out := out ++ [s!"External event ranking, random subcohort n={events.size}, ASCVD cases {(events.filter (·.outcome == 1)).size}"]
  for source in ["CAC_pro","PLA_pro"] do
    let data ← loadTable source (readMarker false)
    out := out ++ [s!"Beijing {source}, n={data.size}, progression {(data.filter (·.outcome == 1)).size}"]
    for s in [Spec.lipid,.both,.interaction,.coupled] do
      out := out ++ [← checked (markerReport data events extra s) source]
  return out ++ ["The external event test changes endpoints. No individual event probability is estimated."]

def invalid : IO UInt32 := do
  IO.eprintln help
  return 2

def report (args : List String) : IO UInt32 := do
  try
    let rows ← match args with
      | [] => checked summary.get "aggregate transfer"
      | ["participants"] => participantReport
      | _ => return ← invalid
    for s in rows do IO.println s
    return 0
  catch err =>
    IO.eprintln err
    return 1

def scenario (args : List String) : IO UInt32 := do
  if args.isEmpty then return ← invalid
  let mut s : State := {}
  let mut out := ["Scenario only. State indices are dimensionless. Breach and clot are not event probabilities."]
  for arg in args do
    let some [years,a,b,c,d] := readNumbers (arg.replace "=" "\t") | return ← invalid
    unless 0 < years && years ≤ 120 && validNumbers [a,b,c,d] do
      IO.eprintln "Use more than 0 and at most 120 years per period, with nonnegative supply, inflammation, erosion and coagulability."
      return 2
    let some state := run {} s [(years,⟨a,b,c,d⟩)] | do
      IO.eprintln "Artery simulation could not keep the state finite. Use smaller drive values or shorter periods."
      return 2
    s := state
    out := out ++ [s!"After +{years} y retained {s.retained} lipid {s.lipid} immune {s.immune} cap {s.cap} mineral {s.mineral} breach {s.breach} clot {s.clot}"]
  for line in out do IO.println line
  return 0

end CLI.Artery
