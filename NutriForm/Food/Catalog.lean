module
public import NutriForm.Paths
public import NutriForm.Food.Composition
public import NutriForm.Numbers

@[expose] public section
namespace NutriForm.Food

/-- Only common definitions with the same unit share a key. IU, RE and RAE,
total folate and DFE, glycosides and aglycones remain separate. -/
def keyOf (k : String) : String :=
  match k with
  | "n1008" | "kkcals" | "j012-6" => "energy"
  | "n1051" | "kwater" | "j012-7" | "a6" => "water"
  | "n1003" | "kprot" | "j012-9" | "a7" => "protein"
  | "n1004" | "kfat" | "j012-12" | "a9" => "fat"
  | "n1005" | "j012-20" => "total-carb"
  | "kcho" => "carb-uk"
  | "j012-15" | "a38" => "available"
  | "n2000" | "ktotsug" | "a19" => "sugars"
  | "n1010" | "ksucr" | "j042-10" | "a15" => "sucrose"
  | "n1011" | "kgluc" | "j042-7" | "a14" => "glucose"
  | "n1012" | "kfruct" | "j042-8" | "a13" => "fructose"
  | "n1009" | "kstar" | "j042-6" | "a22" => "starch"
  | "n1079" | "kaoacfib" | "j012-18" | "a11" => "fiber"
  | "j043-5" => "soluble"
  | "j043-6" => "insoluble"
  | "j043-11" | "a37" => "resistant-starch"
  | "a26" => "inulin"
  | "n1106" | "j012-42" => "a-rae"
  | "kretequ" | "a81" => "a-re"
  | "n1105" | "kret" | "j012-37" | "a76" => "retinol"
  | "n1107" | "kbcar" | "j012-39" | "a78" => "beta-carotene"
  | "n1165" | "kthia" | "j012-49" | "a85" => "b1"
  | "n1166" | "kribo" | "j012-50" | "a86" => "b2"
  | "n1167" | "kniac" | "j012-51" | "a87" => "b3"
  | "n1170" | "kpanto" | "j012-56" | "a90" => "b5"
  | "n1175" | "kvitb6" | "j012-53" | "a91" => "b6"
  | "kbiot" | "j012-57" | "a92" => "b7"
  | "n1177" | "kfolt" | "j012-55" | "a96" => "b9"
  | "n1190" | "a97" => "b9-dfe"
  | "n1186" | "a95" => "folic-acid"
  | "n1178" | "kvitb12" | "j012-54" | "a93" => "b12"
  | "n1162" | "kvitc" | "j012-58" | "a98" => "c"
  | "n1114" | "kvitd" | "j012-43" => "d"
  | "n1111" | "a100" => "d2"
  | "n1112" | "kvitd3" | "a99" => "d3"
  | "n1109" | "katoph" | "j012-44" | "a104" => "e-alpha"
  | "kvite" | "a112" => "e-total"
  | "n1185" | "kvitk1" => "k1"
  | "n1183" => "k2-mk4"
  | "j012-48" => "k-total"
  | "n1180" => "choline"
  | "n1092" | "kk" | "j012-24" | "a70" => "potassium"
  | "n1087" | "kca" | "j012-25" | "a55" => "calcium"
  | "n1090" | "kmg" | "j012-26" | "a64" => "magnesium"
  | "n1089" | "kfe" | "j012-28" | "a62" => "iron"
  | "n1091" | "kp" | "j012-27" | "a69" => "phosphorus"
  | "n1093" | "kna" | "j012-23" | "a72" => "sodium"
  | "n1095" | "kzn" | "j012-29" | "a75" => "zinc"
  | "n1103" | "kse" | "j012-34" | "a71" => "selenium"
  | "ki" | "j012-33" | "a61" => "iodine"
  | "n1258" | "ksatfod" | "a191" => "sfa"
  | "n1292" | "kmonofod" | "a204" => "mufa"
  | "n1293" | "kpolyfod" | "a230" => "pufa"
  | "n1057" | "a234" => "caffeine"
  | "a41" | "j044-17" | "kcita" => "citric"
  | "a44" | "j044-14" | "kmala" => "malic"
  | "j044-22" => "chlorogenic"
  | "f759" => "hesperetin"
  | "f762" => "naringenin"
  | "f789" => "quercetin"
  | "f749" => "catechin"
  | "f753" => "egcg"
  | "f711" => "genistein"
  | "f710" => "daidzein"
  | _ => k

def unitOf : String → Option Measure
  | "g" => some .g | "mg" => some .mg | "µg" => some .mcg
  | "kcal" => some .kcal | "kJ" => some .kj | "IU" => some .iu
  | _ => none

def quantity (raw : String) : Option (Quantity × String) := do
  let fields := raw.splitOn "!"
  let v := fields.headD ""
  let method := fields[1]?.getD ""
  if v.isEmpty then return (.missing, method)
  if v == "T" then return (.trace, method)
  if v == "ND" then return (.undetected, method)
  let approx := v.startsWith "~"
  let lt := v.startsWith "<"
  let x ← CLI.parseRat (if approx || lt then (v.drop 1).toString else v)
  guard (0 ≤ x)
  return (if lt then .below x else if approx || method == "Z" then .estimate x else .value x,method)

def dataDir : IO System.FilePath := do
  return (← NutriForm.Paths.root) / "foods"

def readTable (file : String) : IO (System.FilePath × Array String) := do
  let path := (← dataDir) / file
  unless ← path.pathExists do
    throw <| IO.userError s!"{path}: missing packaged food data. Point NUTRIFORM_DATA_ROOT to the data directory containing foods/."
  return (path, ← IO.FS.lines path)

def readLines (file : String) : IO (Array String) := do
  return (← readTable file).2

def category : String → String
  | "Dairy and Egg Products" => "1"
  | "Poultry Products" => "5"
  | "Breakfast Cereals" => "8"
  | "Fruits and Fruit Juices" => "9"
  | "Pork Products" => "10"
  | "Vegetables and Vegetable Products" => "11"
  | "Nut and Seed Products" => "12"
  | "Beef Products" => "13"
  | "Beverages" => "14"
  | "Finfish and Shellfish Products" => "15"
  | "Legumes and Legume Products" => "16"
  | "Lamb, Veal, and Game Products" => "17"
  | "Cereal Grains and Pasta" => "20"
  | _ => "-"

def tableFor (id : String) : String :=
  if id.startsWith "au" then "au.tsv" else if id.startsWith "jp" then "jp.tsv"
  else if id.startsWith "uk" then "uk.tsv" else "us.tsv"

def description : String → String
  | "lab100" => "Direct-squeezed high-pressure orange juice"
  | "lab50" => "50% orange juice blend"
  | "lab0" => "Orange sugar-matched control"
  | "labglu" => "Glucose control"
  | "oatBran" => "Oat bran, dry weight"
  | "oatHusk" => "Oat husk, dry weight"
  | id => "Orange tissue, experimental fraction " ++ id

def checkedAssay (id : String) : IO (Except String Profile) := do
  let volume := id.startsWith "lab"
  let file := if volume then "trial.csv" else "fiber.csv"
  let (path, lines) ← readTable file
  let names := (lines[0]?.getD "").splitOn ","
  let i := names.idxOf id
  if i < 4 || i ≥ names.length then
    return .error s!"{path}:1: missing assay column for {id}. Restore the packaged assay table."
  if lines.size < 2 then
    return .error s!"{path}: no assay measurements for {id}. Restore the packaged assay table."
  let mut facts := []
  for j in [1:lines.size] do
    let fields := lines[j]!.splitOn ","
    let some unit := unitOf (fields[2]?.getD "") |
      return .error s!"{path}:{j+1}: invalid assay measurement unit. Check the unit column."
    let some value := fields[i]? |
      return .error s!"{path}:{j+1}: missing assay field for {id}. Use an empty field for an unreported amount."
    let some (x,_) := quantity value |
      return .error s!"{path}:{j+1}: invalid assay amount for {id}. Use a nonnegative amount or a supported qualifier."
    facts := Fact.mk (fields[0]?.getD "") (fields[1]?.getD "") unit (fields[3]?.getD "") x "" :: facts
  return .ok {id, title := description id, volume, basis := if volume then 300 else 100,
              source := file, facts := facts.reverse}

def assay (id : String) : IO (Option Profile) := do
  return (← checkedAssay id).toOption

def assayIDs := ["lab100","lab50","lab0","labglu","tissuePeel","tissueMembrane","tissueSac",
                  "tissueSeed","oatHusk","oatBran"]

def parseColumn (line : String) : Option Fact := do
  let ["@",k,g,u,t,_] := line.splitOn "\t" | none
  let unit ← unitOf u
  return ⟨keyOf k,g,unit,t,.missing,""⟩

def parseRow (file : String) (cols : Array Fact) (line : String) : Option Profile := do
  let [id,title,group,detail,raw] := line.splitOn "\t" | none
  let fields := raw.splitOn ","
  guard (fields.length == cols.size)
  let mut facts := []
  for col in cols, v in fields do
    let (q,m) ← quantity v
    facts := {col with amount := q, method := m} :: facts
  return {id, title, basis := 100, source := file ++ " · " ++ group ++ " · " ++ detail,
          category := category group, facts := facts.reverse}

def checkedLookup (id : String) : IO (Except String Profile) := do
  if assayIDs.contains id then return ← checkedAssay id
  let file := tableFor id
  let (path, lines) ← readTable file
  let mut cols : Array Fact := #[]
  for i in [:lines.size] do
    let line := lines[i]!
    if line.startsWith "@\t" then
      let some col := parseColumn line |
        return .error s!"{path}:{i+1}: invalid food column. Check the column definition and unit."
      cols := cols.push col
    else if line.startsWith (id ++ "\t") then
      let some profile := parseRow file cols line |
        return .error s!"{path}:{i+1}: invalid record for food {id}. Check the nutrient amounts and column count."
      return .ok profile
  if cols.isEmpty then
    return .error s!"{path}: missing nutrient columns. Restore the packaged food table."
  return .error s!"Food ID '{id}' was not found in {path}. Run nutriform food find TEXT to look up IDs."

def lookup (id : String) : IO (Option Profile) := do
  return (← checkedLookup id).toOption

def checkedProcessRow (id : String) : IO (Except String Process) := do
  let (path, lines) ← readTable "retention.tsv"
  for i in [:lines.size] do
    let line := lines[i]!
    if line.startsWith (id ++ "\t") then
      let [_,group,title,row] := line.splitOn "\t" |
        return .error s!"{path}:{i+1}: invalid USDA retention row. Check the rule columns."
      let mut factors := []
      for field in row.splitOn "," do
        let [k,v] := field.splitOn "=" |
          return .error s!"{path}:{i+1}: invalid USDA retention factor. Use KEY=PERCENT."
        let some pct := CLI.parseRat v |
          return .error s!"{path}:{i+1}: invalid USDA retention percentage. Supply a number."
        factors := (keyOf k,pct/100) :: factors
      return .ok ⟨id,group,title,factors⟩
  return .error s!"USDA retention rule '{id}' was not found in {path}. Run nutriform food rules TEXT to find rule codes."

def processRow (id : String) : IO (Option Process) := do
  return (← checkedProcessRow id).toOption

end NutriForm.Food
