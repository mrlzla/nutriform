module
public import NutriForm.Validation.RepeatMeals

/-! Separating a general meal contrast from a personal contrast. These use
    data from other people at the same site, outside the external scores. -/
@[expose] public section
namespace NutriForm.Validation.RepeatEvidence
open RepeatMeals

def targets := [Target.mean,.peak,.positive]

def visitPairs (data : Array Visit) (count : Nat) : Array (Array Visit) := Id.run do
  let mut sets : Std.HashMap (Key × String) (Array Visit) := {}
  for v in data do
    let k := ((v.study,v.person),v.food)
    sets := sets.insert k ((sets.getD k #[]).push v)
  return sets.toArray.filterMap fun (_,g) =>
    if g.size < count then none else some (g.qsort fun a b => a.minute < b.minute)

def avgF (xs : Array Float) := xs.sum / Float.ofNat xs.size

/-- Two repeats per food. First exposure and retest are paired by person. -/
def noise (data : Array Visit) : Option (List String) := do
  let groups := visitPairs data 2
  let names := (data.toList.map fun r => (r.study,r.food)).eraseDups
  let mut lines := ["study,food,target,people,mean_first,mean_second,within_sd,mean_abs_gap,median_abs_gap,p90_abs_gap"]
  for (study,food) in names do
    let pairs := groups.filter (fun g => g[0]!.study == study && g[0]!.food == food)
    if pairs.size < 5 then continue
    for target in targets do
      let x ← pairs.mapM (fun g => outcome target g[0]!.trace)
      let y ← pairs.mapM (fun g => outcome target g[1]!.trace)
      let gaps := y.zipWith (· - ·) x
      let absGap := (gaps.map Float.abs).qsort (· < ·)
      let sd := (avgF (gaps.map (fun v => v*v))/2).sqrt
      let median := (absGap[(absGap.size-1)/2]!+absGap[absGap.size/2]!)/2
      let limit := absGap[(9*absGap.size-1)/10]!
      lines := lines ++ [s!"{study},{food},{target.label},{x.size},{avgF x},{avgF y},{sd},{avgF absGap},{median},{limit}"]
  return lines

structure Contrast where
  id : Nat
  initial : Float
  later : Float

/-- For four or more visits, use the first two for calibration and last two
    for testing. All training windows must close before both test blocks. -/
def contrastsFor (groups : Array (Array Visit)) (foodA foodB : String)
    (t : Target) (n : Nat) : Option (List Contrast) := do
  guard (n == 1 || n == 2)
  let mut byId : Std.HashMap Nat (Array Visit) := {}
  for g in groups do
    if g[0]!.food == foodA then byId := byId.insert g[0]!.person g
  let mut rows := []
  for b in groups do
    if b[0]!.food != foodB then continue
    let some a := byId[b[0]!.person]? | continue
    guard (a[0]!.study == b[0]!.study && a.size ≥ 2*n && b.size ≥ 2*n)
    if max a[n-1]!.minute b[n-1]!.minute + 120 > min a[a.size-n]!.minute b[b.size-n]!.minute then continue
    let value := fun (samples : Array Visit) => do
      let xs ← samples.mapM (fun v => outcome t v.trace)
      return avgF xs
    let initial := (← value (b.extract 0 n)) - (← value (a.extract 0 n))
    let later := (← value (b.extract (b.size-n) b.size)) - (← value (a.extract (a.size-n) a.size))
    rows := ⟨b[0]!.person,initial,later⟩ :: rows
  return rows

/-- Clinical outcomes of other participants' later visits never inform the
    comparison model. Only their first-block contrasts are observed. -/
def peerReport (data : Array Visit) : Option (List String) := do
  let mut out := ["study,first_food,second_food,visits_per_food_per_block,target,people,observed_mean,zero_mae,peers_mae,personal_mae,personal_order,peers_order"]
  for study in ["FoodYou","Stanford"] do
    let selected := data.filter (·.study == study)
    let labels := (selected.toList.map Visit.food).eraseDups.mergeSort (· ≤ ·)
    for n in [1,2] do
      let groups := visitPairs selected (2*n)
      for a in labels do
        for b in labels do
          if a ≥ b then continue
          for t in targets do
            let rows ← contrastsFor groups a b t n
            if rows.length < 5 then continue
            guard ((rows.map Contrast.id).eraseDups.length == rows.length)
            let sum := (rows.map (·.initial)).sum
            let peer := fun (p : Contrast) => (sum-p.initial)/Float.ofNat (rows.length-1)
            let avg := fun f => avgF (rows.map f).toArray
            let mae := fun f => avg (fun p => (p.later-f p).abs)
            let acc := fun f => avg (fun p => rankAccuracy (f p) p.later)
            let key := s!"{study},{a},{b},{n},{t.label},{rows.length}"
            let scores := s!"{avg (·.later)},{avg (·.later.abs)},{mae peer},{mae Contrast.initial},{acc Contrast.initial},{acc peer}"
            out := out ++ [key ++ "," ++ scores]
  return out

def run (peers : Bool) : IO UInt32 := do
  let some data ← load | return 2
  let some lines := (if peers then peerReport data else noise data) | return 1
  for line in lines do IO.println line
  return 0

end NutriForm.Validation.RepeatEvidence
