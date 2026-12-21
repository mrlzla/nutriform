module
public import NutriForm.Validation.Reliability
public import NutriForm.Numbers
public import NutriForm.Validation.StudyRegistry

/-! Recalibrate on the reviewed expansion without touching either set of held-out effects.
    Training effects are native differences or log ratios. -/
@[expose] public section
namespace NutriForm.Validation.Expanded

open ClaimTransfer Reliability

structure Row where
  family : String
  cohort : String
  role : String
  unit : String
  effect : Rat
  se : Option Float

def Row.source (r : Row) := r.role == "training" || r.role == "added"

def parse (fields : List String) : Option Row := do
  let [family,cohort,role,unit,effect,se,label] := fields | none
  let f ← families.find? (·.id == family)
  guard (f.scale.unit == unit && !cohort.isEmpty && ["training","added","test","newtest"].contains role)
  let x ← CLI.parseRat effect
  guard ((!f.scale.isRatio || x > 0) && (CLI.ratToFloat x).isFinite)
  let err ← if se == "NA" then do
      guard (label == "unavailable")
      pure none
    else do
      let v := CLI.ratToFloat (← CLI.parseRat se)
      guard (v > 0 && v.isFinite)
      pure (some v)
  return ⟨family,cohort,role,unit,x,err⟩

def panel : Option (List Row) := do
  let rows ← (StudyRegistry.read "expanded" (include_str "../../data/curated/studies/expanded.tsv")
    ["family","cohort","role","unit","effect","se","precision"] parse).toOption
  let names := rows.map (·.cohort)
  guard (names.eraseDups.length == rows.length)
  for f in families do
    let subset := rows.filter (·.family == f.id)
    for (role,ids) in [("training",f.training),("test",f.excluded)] do
      let group := subset.filter (·.role == role)
      guard (group.length == ids.length)
      for id in ids do
        let r ← observation f id
        let entry ← group.find? (·.cohort == r.cohort)
        guard ((entry.effect-r.value).abs ≤ 1/1000000)
    let fresh := subset.filter fun r => r.role == "added" || r.role == "newtest"
    guard (fresh.isEmpty || (fresh.filter (·.role == "newtest")).length == 1)
  return rows

def working (f : Family) (r : Row) : Float :=
  if f.scale.isRatio then (CLI.ratToFloat r.effect).log else CLI.ratToFloat r.effect

def back (f : Family) (x : Float) := if f.scale.isRatio then x.exp else x

def fitGroup (f : Family) (train : List Row) (p : Float) (precision : Bool) :
    Option ReliabilityFit.Result := do
  guard (train.all fun r => r.source && r.family == f.id)
  let ses := train.map fun r => if precision then r.se.getD 0 else 0
  ReliabilityFit.fitWithSE (train.map (working f)) ses (← reference f.scale) p

def forecast (f : Family) (rs : List Row) : Option (List (List String)) := do
  let train := rs.filter Row.source
  let test := rs.filter (!·.source)
  let old := train.filter (·.role == "training")
  let z := CLI.ratToFloat f.scale.nullValue
  let total := (train.map fun r => CLI.ratToFloat r.effect).sum
  let raw := total / train.length.toFloat
  let cautious := (total+z)/(train.length.toFloat+1)
  let mut out := #[]
  for pct in levels do
    let p := pct.toFloat / 100
    let baseline ← fitGroup f old p false
    let equal ← fitGroup f train p false
    let precise ← fitGroup f train p true
    let values := [z,raw,cautious,back f baseline.estimate,back f equal.estimate,
      back f precise.estimate,precise.sd]
    guard (values.all Float.isFinite)
    for t in test do
      out := out.push ([f.id,toString pct,f.scale.unit,String.intercalate "|" (train.map (·.cohort)),
        t.role,t.cohort,toString (CLI.ratToFloat t.effect)] ++ values.map toString)
  return out.toList

def majority (xs : List Int) : Int :=
  if 2*(xs.filter (· > 0)).length > xs.length then 1
  else if 2*(xs.filter (· < 0)).length > xs.length then -1 else 0

/-- Count strict majorities of the original direction. An exact tie in a
    published contrast remains a zero vote when the comparator is reversed. -/
def probability (p : Rat) (needed : Nat) (xs : List Int) : Rat :=
  if needed == 0 then 1 else
  match xs with
  | [] => 0
  | x :: rest =>
    let q := if x == 0 then 0 else if x > 0 then 1-p else p
    q*probability p (needed-1) rest + (1-q)*probability p needed rest

def stability (f : Family) (rs : List Row) : Option (List (List String)) := do
  let z := f.scale.nullValue
  let sign := fun (r : Row) => direction (r.effect-z)
  let votes := rs.map sign
  let d := majority votes
  let train := rs.filter Row.source
  let test := rs.filter (!·.source)
  let agree := d != 0 && direction (train.map (fun r => r.effect-z)).sum == d &&
    test.all (fun r => sign r == d)
  let stable := d != 0 && votes.all fun x => majority (votes.erase x) == d
  let label := if d > 0 then "higher" else if d < 0 then "lower" else "tie"
  let addedOpposite := d != 0 && majority ((-d)::votes) == d
  return levels.map fun (pct : Nat) =>
    let q := probability ((pct : Rat)/100) (votes.length/2+1) (votes.map (· * d))
    let pass := stable && agree && decide (q ≥ 9/10)
    [f.id,toString pct,toString train.length,toString test.length,
     toString (rs.filter (·.se.isSome)).length,toString (votes.filter (· > 0)).length,
     toString (votes.filter (· < 0)).length,toString (votes.filter (· == 0)).length,
     label,toString agree,toString stable,toString addedOpposite,
     if d == 0 then "NA" else DiabetesLong.decimal 9 q,toString pass]

/-- Selection diagnostics use normalized inverse publication probabilities
    in the training data. Unknown precision is bounded by both assignments. -/
def selection (f : Family) (rs : List Row) : Option (List (List String)) := do
  let train := rs.filter Row.source
  let test := rs.filter (!·.source)
  let xs := train.map (working f)
  let d : Float := if xs.sum > 0 then 1 else if xs.sum < 0 then -1 else 0
  let mut out := #[]
  for k in ([1,2,5] : List Nat) do
    for mode in ["aligned","opposite","clear","clear_or_missing"] do
      let ws := train.map fun r =>
        let y := working f r
        let preferred : Bool := match mode with
          | "aligned" => y*d > 0
          | "opposite" => y*d < 0
          | _ => match r.se with
            | some se => y.abs > 1.96*se
            | none => mode == "clear_or_missing"
        if preferred then 1 / k.toFloat else (1 : Float)
      let mu := (List.zipWith (· * ·) ws xs).sum / ws.sum
      let estimate := back f mu
      let mae := (test.map (fun t => (estimate-CLI.ratToFloat t.effect).abs)).sum / test.length.toFloat
      guard (estimate.isFinite && mae.isFinite)
      out := out.push [f.id,mode,toString k,f.scale.unit,toString train.length,
        toString (train.filter (·.se.isSome)).length,toString estimate,toString mae]
  return out.toList

def table (mode : String) : Option (String × (Family → List Row → Option (List (List String)))) :=
  match mode with
  | "expanded" => some ("family,pct,unit,sources,role,excluded,observed,null,raw,cautious,legacy,equal_spread,with_se,working_sd",forecast)
  | "survival" => some ("family,pct,train,test,precision,higher,lower,zero,direction,all_agree,loo,one_more_opposite,retained,passes",stability)
  | "selection" => some ("family,publication_favors,relative_probability,unit,train,precision,weighted_estimate,excluded_mae",selection)
  | _ => none

end NutriForm.Validation.Expanded
