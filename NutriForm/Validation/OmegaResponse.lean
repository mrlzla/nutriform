module
public import NutriForm.Validation.MechanismResult
public import NutriForm.Statistics
public import NutriForm.Numbers

/-! Diet contrasts are oriented intervention versus comparator. All responses are log ratios.
    Tissue fractions and plasma concentrations have separate validation families. -/
@[expose] public section
namespace NutriForm.Validation.OmegaResponse

open Statistics

structure Pair where
  study : String
  matrix : String
  ala₀ : Float
  la₀ : Float
  ala₁ : Float
  la₁ : Float
  epa : Float
  dha : Float

def scalar (s : String) : Option Float := do
  let r ← CLI.parseRat s
  let x := Float.ofInt r.num / Float.ofNat r.den
  guard (x.isFinite && x > 0)
  return x

def parse (s : String) : Option Pair := do
  let study :: matrix :: values := s.splitOn "\t" | none
  let [a,l,b,h,e₀,e₁,d₀,d₁] ← values.mapM scalar | none
  guard (!study.isEmpty && ["PL","RBC","plasma"].contains matrix && a+l < 100 && b+h < 100)
  return ⟨study,matrix,a,l,b,h,(e₁/e₀).log,(d₁/d₀).log⟩

def panel : Option (List Pair) := do
  let file := include_str "../../data/curated/studies/omega-response.tsv"
  let header :: lines := file.trimAscii.toString.splitOn "\n" | none
  guard (header == "study\tmatrix\tala0\tla0\tala1\tla1\tepa0\tepa1\tdha0\tdha1")
  let rows ← lines.mapM parse
  guard (rows.length == 13 && (rows.map (·.study)).eraseDups.length == 11)
  return rows

inductive Model where
  | precursor | ratio | competition | additive | interaction

def arm (m : Model) (a l : Float) : Array Float :=
  let x := ((0.5+a)/1.5).log
  let z := ((3+l)/8).log
  match m with
  | .precursor => #[x]
  | .ratio => #[(a/l).log]
  | .competition => #[(a/(1+a+l/6)).log]
  | .additive => #[x,z]
  | .interaction => #[x,z,x*z]

def features (m : Model) (r : Pair) :=
  (arm m r.ala₁ r.la₁).zipWith (· - ·) (arm m r.ala₀ r.la₀)

def fit (m : Model) (train : List Pair) (outcome : Pair → Float) : Option (Array Float) := do
  let first ← train.head?
  let n := (features m first).size
  let mut x := #[]
  let mut y := #[]
  for r in train do
    let w := 1 / (train.filter (·.study == r.study)).length.toFloat.sqrt
    x := x.push ((features m r).map (· * w))
    y := y.push (w * outcome r)
  for j in [:n] do
    x := x.push ((Array.range n).map (fun i => if i == j then (0.1 : Float).sqrt else 0))
    y := y.push 0
  leastSquares x y

def predict (m : Model) (train : List Pair) (outcome : Pair → Float) (r : Pair) :
    Option Float := do
  guard (train.all fun s => s.study != r.study && s.matrix == "PL")
  return dot (features m r) (← fit m train outcome)

def tests (rows : List Pair) (r : Pair) (tag : String) (outcome : Pair → Float) :
    Option (List MechanismResult) := do
  let train := rows.filter fun s => s.study != r.study && s.matrix == "PL"
  let ids := (train.map (·.study)).eraseDups
  guard (ids.length ≥ 7)
  let name := "omega-" ++ tag ++ "-" ++ r.matrix
  let additive ← predict .additive train outcome r
  let interaction ← predict .interaction train outcome r
  let row := fun family base ext =>
    (⟨family,r.study,ids,"log ratio",outcome r,base,ext⟩ : MechanismResult)
  return [row name additive interaction,
    row (name ++ "-LA") (← predict .precursor train outcome r) additive,
    row (name ++ "-competition") (← predict .ratio train outcome r)
      (← predict .competition train outcome r)]

/-- Direct marine intake is a different intervention. Calibrate log response per
    gram of achieved EPA+DHA difference in chronic headache, then transfer to
    migraine. The source and target both use red-cell final medians. -/
def marine : List MechanismResult := Id.run do
  let mut out := []
  for (tag,source,control,h3,h3l6) in
      [("epa",(1.42/0.59 : Float),0.44,0.84,0.84),
       ("dha",(6.79/3.92 : Float),3.4,5.5,5.0)] do
    for (dose,level) in [((1.484 : Float),h3),(1.341,h3l6)] do
      let y := (level / control : Float).log
      let fitValue := source.log * ((dose - 0.080)/(1.482-0.076))
      out := out ++ [⟨"marine-" ++ tag,"Migraine",["ChronicHeadache"],"log ratio",y,0,fitValue⟩]
  return out

/-- Cross-assay bridge from measured precursor ratios, not a causal pathway.
    The second check uses the same precursor shift as the first, plus a
    proportional transfer from ARA/EPA to the stimulated product ratio. -/
def mediators : List MechanismResult :=
  let aaSlope := (20.7/12.9 : Float).log / (10.5-3.8)
  let aaPred := aaSlope * (10-2.5)
  let hdSlope := (173.7/72.6 : Float).log / (6.79/3.92 : Float).log
  [⟨"omega-ara-epa","Sergeant",["Liou"],"log ratio",(1.39 : Float).log,0,aaPred⟩,
   ⟨"omega-5hete-5hepe","Sergeant",["Liou"],"log ratio",(1.53 : Float).log,0,aaPred⟩,
   ⟨"omega-17hdha","PostTrauma",["ChronicHeadache"],"log ratio",
     (0.19/0.066 : Float).log,0,hdSlope * (5.3/4.7 : Float).log⟩]

def results : Option (List MechanismResult) := do
  let rows ← panel
  let mut out := marine ++ mediators
  for r in rows do
    out := out ++ (← tests rows r "epa" Pair.epa) ++ (← tests rows r "dha" Pair.dha)
  guard (out.all MechanismResult.valid)
  return out

end NutriForm.Validation.OmegaResponse
