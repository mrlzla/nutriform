module
public import NutriForm.Validation.RegressionCheck
public import NutriForm.Validation.Sensitivity
public import NutriForm.Paths
public import NutriForm.Validation.MealHistory

/-! Single-mediator, additive structural regressions on ordered observations.
    A nonzero product alone does not establish a causal mechanism. -/
@[expose] public section
namespace NutriForm.Validation.SequentialMediation
open VascularRisk (Vec)
open MealHistory (scalar mean)

structure Path where
  study : String
  contrast : String
  early : Nat
  horizon : Nat
  marker : String
  endpoint : String
  deriving BEq, Hashable, Inhabited

def Path.label (k : Path) :=
  s!"{k.study},{k.contrast},{k.early},{k.horizon},{k.marker},{k.endpoint}"

/-- Compile the reviewed study schedule into the executable. An ambiguous
    path, unknown transformation or reversed schedule invalidates the registry. -/
def registry : Option (Std.HashMap Path String) := do
  let text := include_str "../../data/curated/studies/mediation-paths.tsv"
  let h :: rows := text.trimAscii.toString.splitOn "\n" | none
  guard (h == "study\tcontrast\tday_m\tday_y\tmediator\toutcome\ttransform" && !rows.isEmpty)
  let mut table : Std.HashMap Path String := {}
  for row in rows do
    let [s,c,m,y,k,o,t] := row.splitOn "\t" | none
    let key := Path.mk s c (← m.toNat?) (← y.toNat?) k o
    guard (key.early > 0 && key.early < key.horizon && !table.contains key)
    guard (["level","log_level","weight_change","change","log_ratio"].contains t)
    table := table.insert key t
  return table

def Path.transform (k : Path) := registry.bind fun t => t[k]?
def Path.valid (k : Path) : Bool := k.transform.isSome

structure Baseline where
  weight : Float
  y : Float
  marker : Option Float
  deriving Inhabited

structure Case where
  id : Nat
  active : Bool
  x : Baseline
  m : Float
  change : Float
  deriving Inhabited

structure Entry where
  key : Path
  id : Nat
  active : Bool
  values : Array (Option Float)
  deriving Inhabited

def header := "study\tcontrast\tperson\tassigned\tday_m\tday_y\tmediator\toutcome\tweight0\tm0\tm1\ty0\ty1\tinsulin0\tinsulin1"

def parse (line : String) : Option Entry := do
  let s :: c :: i :: a :: m :: y :: k :: o :: xs := line.splitOn "\t" | none
  let p := Path.mk s c (← m.toNat?) (← y.toNat?) k o
  let id ← i.toNat?
  guard (p.valid && id > 0 && ["0","1"].contains a && xs.length == 7)
  let v ← xs.toArray.mapM fun t => if t == "NA" then some none else some <$> scalar t
  guard (v.all (fun z => z.all (· ≥ 0)))
  return ⟨p,id,a == "1",v⟩

structure Early where
  id : Nat
  active : Bool
  x : Baseline
  m : Float
  deriving Inhabited

/-- Only fields recorded through the intermediate visit are read. -/
def Entry.early (r : Entry) : Option Early := do
  let v := r.values
  let transform ← r.key.transform
  guard (v.size == 7)
  let w ← v[0]!
  let early ← v[2]!
  let y ← v[3]!
  let base ← if r.key.endpoint == "homa" then (fun i => y*i/405) <$> v[5]! else some y
  guard (w > 0 && base > 0)
  let mut prior : Option Float := none
  let mut m := early
  if transform == "log_level" then
    guard (early > 0)
    m := Float.log early
  else if transform != "level" then
    let x ← v[1]!
    guard (x > 0)
    if transform == "weight_change" then
      guard ((x-w).abs < 1e-6)
      m := early - x
    else
      prior := some x
      if transform == "change" then m := early - x
      else
        guard (early > 0)
        m := Float.log (early/x)
  guard m.isFinite
  return ⟨r.id,r.active,⟨w,base,prior⟩,m⟩

def Entry.complete (r : Entry) : Option Case := do
  let p ← r.early
  let y ← r.values[4]!
  let finalY ← if r.key.endpoint == "homa" then (fun i => y*i/405) <$> r.values[6]! else some y
  guard (finalY > 0)
  let outcome := Float.log (finalY/p.x.y)
  guard outcome.isFinite
  return ⟨r.id,r.active,p.x,p.m,outcome⟩

abbrev Panel := Array Case
structure Group where
  key : Path
  roster : Nat
  active : Nat
  rows : Panel
  intermediates : Array Early
  deriving Inhabited

def groups (data : Array Entry) : Option (Array Group) := do
  let mut table : Std.HashMap Path (Array Entry) := {}
  let mut order := #[]
  for r in data do
    if !table.contains r.key then order := order.push r.key
    table := table.insert r.key ((table.getD r.key #[]).push r)
  order.mapM fun k => do
    let all := table[k]!
    guard ((all.map (·.id)).toList.eraseDups.length == all.size)
    let rows := all.filterMap Entry.complete
    guard (rows.countP (·.active) ≥ 4 && rows.countP (!·.active) ≥ 4)
    return Group.mk k all.size (all.countP (·.active)) rows (all.filterMap Entry.early)

def load : IO (Option (Array Group)) := do
  let path ← NutriForm.Paths.data "build/mediation/panel.tsv"
  unless ← System.FilePath.pathExists path do
    IO.eprintln "Prepare the ordered records using scripts/prepare_mediation.py"
    return none
  let lines ← IO.FS.lines path
  unless lines[0]? == some header do
    IO.eprintln s!"{path}:1: expected TSV columns {header}"
    return none
  let some plans := registry | do IO.eprintln "Invalid compiled mediation study schedule."; return none
  let mut entries := #[]
  let mut seen : Std.HashSet (Path × Nat) := {}
  let mut counts : Std.HashMap Path (Nat × Nat) := {}
  for i in [1:lines.size] do
    let some r := parse lines[i]! | do
      IO.eprintln s!"{path}:{i+1}: invalid record, check registered pathway, dates, assignment and nonnegative values"
      return none
    if seen.contains (r.key,r.id) then
      IO.eprintln s!"{path}:{i+1}: duplicate participant within {r.key.label}"
      return none
    seen := seen.insert (r.key,r.id)
    entries := entries.push r
    if r.complete.isSome then
      let (a,b) := counts.getD r.key (0,0)
      counts := counts.insert r.key (if r.active then (a+1,b) else (a,b+1))
  let mut failed := false
  for (key,_) in plans do
    let (a,b) := counts.getD key (0,0)
    if a < 4 || b < 4 then
      IO.eprintln s!"{path}: {key.label}: need ≥4 complete cases per arm, found {a} and {b}"
      failed := true
  if failed then return none
  return groups entries

def design (x : Baseline) (active : Bool) : Vec :=
  #[1,if active then 1 else 0, Float.log (x.weight/80),Float.log x.y] ++
    (x.marker.map (fun v => #[Float.log v])).getD #[]

abbrev dot := NutriForm.Statistics.dot

def ols (xs : Array Vec) (y : Vec) : Option Vec := do
  let first ← xs[0]?
  guard (y.size > first.size + 1)
  Regression.verifiedOLS xs y

structure Fit where
  mediator : Vec
  reduced : Vec
  beta : Float
  residualRatio : Float
  deriving Inhabited

def Fit.a (f : Fit) := f.mediator[1]!
def Fit.total (f : Fit) := f.reduced[1]!
def Fit.indirect (f : Fit) := f.a * f.beta
def Fit.direct (f : Fit) := f.total - f.indirect

/-- Forecast using the realized intermediate measurement. Until it arrives
    the fitted conditional mean of M recovers the reduced forecast exactly. -/
def Fit.forecast (f : Fit) (x : Baseline) (active : Bool) (measured : Option Float) : Option Float := do
  let z := design x active
  guard (z.size == f.reduced.size && z.size == f.mediator.size)
  let baseline := dot z f.reduced
  let result := match measured with
    | none => baseline
    | some m => baseline + f.beta*(m - dot z f.mediator)
  guard result.isFinite
  return result

def candidate (rows : Panel) : Option Fit := do
  guard (rows.size ≥ 7 && rows.any (·.active) && rows.any (!·.active))
  let xs := rows.map fun r => design r.x r.active
  let m := rows.map Case.m
  let y := rows.map Case.change
  -- Check all three vectors together in checkFit, including the recovered
  -- full outcome vector. Avoid certifying the first two twice.
  guard (rows.size > (← xs[0]?).size + 1)
  let alpha ← NutriForm.Statistics.leastSquares xs m
  let reduced ← NutriForm.Statistics.leastSquares xs y
  let u := m.zipWith (fun v x => v-dot alpha x) xs
  let v := y.zipWith (fun a x => a-dot reduced x) xs
  let s := dot u u
  guard (s > 1e-10)
  let b := dot u v / s
  let e := v.zipWith (fun j k => j-b*k) u
  let ratio := (dot e e / s).sqrt
  guard (ratio.isFinite && ratio > 0)
  return ⟨alpha,reduced,b,ratio⟩

/-- Reconstruct the coefficients of Y ~ X + M in the original coordinates.
    The residualized slope is the final coefficient, not a separate design. -/
def Fit.outcome (f : Fit) : Vec :=
  (f.reduced.zipWith (fun theta a => theta - f.beta*a) f.mediator).push f.beta

structure Evidence (f : Fit) where
  mediator : Regression.Certificate f.mediator.size
  reduced : Regression.Certificate f.reduced.size
  outcome : Regression.Certificate f.outcome.size

def checkFit (rows : Panel) (f : Fit) : Option (Evidence f) := do
  let xs := rows.map fun r => design r.x r.active
  let full := rows.map fun r => (design r.x r.active).push r.m
  let y := rows.map Case.change
  let mediator ← Regression.verify xs (rows.map Case.m) f.mediator
  let reduced ← Regression.verify xs y f.reduced
  let outcome ← Regression.verify full y f.outcome
  return ⟨mediator,reduced,outcome⟩

def fit (rows : Panel) : Option Fit := do
  let f ← candidate rows
  let _ ← checkFit rows f
  return f

def certificateHeader := "study,contrast,day_m,day_y,mediator,outcome,model,rows,columns,coefficient,fitted_bits,error_1e18"

def certificateRows (g : Group) (name : String) (values : Vec)
    (c : Regression.Certificate values.size) : List String :=
  (List.finRange values.size).map fun i =>
    s!"{g.key.label},{name},{g.rows.size},{values.size},{i.val},{values[i.val].toBits},{c.units i}"

def certificates : IO UInt32 := do
  let some groups ← load | return 2
  let mut lines := #[certificateHeader]
  for g in groups do
    let some f := candidate g.rows | do
      IO.eprintln s!"{g.key.label}: regression failed before certification"
      return 1
    let some cert := checkFit g.rows f | do
      IO.eprintln s!"{g.key.label}: could not certify a unique optimum and errors ≤ 1e-8"
      return 1
    lines := lines ++ (certificateRows g "mediator" f.mediator cert.mediator ++
      certificateRows g "reduced" f.reduced cert.reduced ++
      certificateRows g "outcome" f.outcome cert.outcome).toArray
  for line in lines do IO.println line
  return 0

/-- Aggregates required to evaluate the sensitivity curve without the panel. -/
structure Curve where
  a : Float
  beta : Float
  total : Float
  residualRatio : Float

def Fit.curve (f : Fit) : Curve := ⟨f.a,f.beta,f.total,f.residualRatio⟩

/-- Under correlated structural errors, rho is an assumption. Its value
    cannot be estimated from the two observed regressions. -/
def Curve.atRho (f : Curve) (rho : Rat) : Option Sensitivity.Effects :=
  Sensitivity.evaluateFit f.a f.beta f.total f.residualRatio rho

def Curve.tipping (f : Curve) := f.beta / (f.beta*f.beta + f.residualRatio*f.residualRatio).sqrt
def Fit.atRho (f : Fit) := f.curve.atRho
def Fit.tipping (f : Fit) := f.curve.tipping

/-- Store the UInt64 bit patterns of binary64 values as unsigned decimal
    integers. Lean's default decimal renderer rounds to six places. -/
def modelHeader := "study\tcontrast\tday_m\tday_y\tmediator\toutcome\tactive\treference\toverlap_bits\ta_bits\tbeta_bits\ttotal_bits\tratio_bits\tse_bits"

def encode (g : Group) (f : Fit) (support se : Float) : String :=
  let n := g.rows.countP (·.active)
  let bits := [support,f.a,f.beta,f.total,f.residualRatio,se].map (fun x => toString x.toBits)
  String.intercalate "\t" (g.key.label.splitOn "," ++ [toString n,toString (g.rows.size-n)] ++ bits)

def decode (fields : List String) : Option (Curve × Float × Float) := do
  let [support,a,b,total,ratio,se] ← fields.mapM (fun t => do
    let bits ← t.toNat?
    guard (bits < 2^64)
    let v := Float.ofBits bits.toUInt64
    guard v.isFinite
    return v) | none
  guard (0 ≤ support && support ≤ 1 && ratio > 0 && se ≥ 0)
  return (⟨a,b,total,ratio⟩,support,se)

def jackknife (rows : Panel) : Option Vec := do
  let mut variance := Array.replicate 3 (0.0 : Float)
  for active in [true,false] do
    let mut scores := #[]
    for i in [:rows.size] do
      if rows[i]!.active == active then
        let f ← fit (rows.eraseIdx! i)
        scores := scores.push #[f.total,f.direct,f.indirect]
    for j in [:3] do
      let v := scores.map (·[j]!)
      let n := v.size.toFloat
      guard (n > 1)
      variance := variance.modify j (· + NutriForm.Statistics.jackknifeVariance v)
  return variance.map Float.sqrt

def overlap (xs : Panel) : Option Float := do
  let a := (xs.filter (·.active)).map Case.m
  let b := (xs.filter (!·.active)).map Case.m
  let lo := max (← a.min?) (← b.min?)
  let hi := min (← a.max?) (← b.max?)
  return (xs.countP fun x => x.m ≥ lo && x.m ≤ hi).toFloat / xs.size.toFloat

def outHeader := "study,contrast,day_m,day_y,mediator,outcome,assigned_n,reference_n,used_active,used_reference,overlap,a,b,total,direct,indirect,se_total,se_direct,se_indirect,rho_zero,indirect_rho_minus_03,indirect_rho_plus_03"

def report (gs : Array Group) (calibrate : Bool) : Except String (Array String) := do
  let mut lines := #[if calibrate then modelHeader else outHeader]
  for g in gs do
    let some f := fit g.rows | throw s!"{g.key.label}: regression or coefficient certification failed, check rank, residual variation and the 1e-8 error limit"
    let some se := jackknife g.rows | throw s!"{g.key.label}: leave-one-out fit failed"
    let some support := overlap g.rows | throw s!"{g.key.label}: missing comparison arm"
    if calibrate then
      lines := lines.push (encode g f support se[2]!)
    else
      let n := g.rows.countP (·.active)
      let info := s!"{g.key.label},{g.active},{g.roster-g.active},{n},{g.rows.size-n},{support}"
      let some [base,lo,hi] := [(0 : Rat),-3/10,3/10].mapM f.atRho
        | throw s!"{g.key.label}: sensitivity check failed"
      let effects := s!"{f.a},{f.beta},{f.total},{Sensitivity.decimal base.direct},{Sensitivity.decimal base.indirect},{se[0]!},{se[1]!},{se[2]!}"
      let probes := s!"{Sensitivity.decimal lo.indirect},{Sensitivity.decimal hi.indirect}"
      lines := lines.push s!"{info},{effects},{f.tipping},{probes}"
  return lines

def run (calibrate := false) : IO UInt32 := do
  let some data ← load | return 2
  match report data calibrate with
  | .error msg => IO.eprintln msg; return 1
  | .ok scores =>
    for s in scores do IO.println s
    return 0
end NutriForm.Validation.SequentialMediation
