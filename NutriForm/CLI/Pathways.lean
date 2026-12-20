module

public import NutriForm.Validation.SugarHoldout
public import NutriForm.Validation.Flavanone

@[expose] public section
namespace CLI.IR.Pathways
open NutriForm.Insulin NutriForm.Insulin.Integration NutriForm.Validation.Sugar

def help := "nutriform ir validate sugars [csv]\n" ++
  "nutriform ir fructose [GRAMS] | matrix | adapt\n" ++
  "nutriform ir process PRODUCT GRAMS [HALF_MIN FIBER_EFFECT HESPERIDIN_EFFECT]\n" ++
  "nutriform ir course PRODUCT GRAMS_PER_DAY add|replace DAYS [ACTIVITY MINUTES KG SLEEP_HOURS REST_DAYS]\n" ++
  "Activity: sitting walk brisk resistance cycle. Sleep 4–12 hours. Grams are available carbohydrate.\n" ++
  "Products: " ++ String.intercalate " " (products.map Product.id)

def invalid : IO UInt32 := do
  IO.eprintln help
  return 2

def precise (x : Rat) : String :=
  let n := (x.num.natAbs * 20000 + x.den) / (2 * x.den)
  let sign := if x < 0 && n != 0 then "-" else ""
  let part := (toString (10000 + n % 10000)).drop 1
  s!"{sign}{n / 10000}.{part}"

def verify (csv : Bool) : IO UInt32 := do
  let some fitted := best.get | do
    IO.eprintln "No feasible calibration."
    return 1
  let some fs := forecasts.get | do
    IO.eprintln "A simulation or readout was infeasible. No test cases were dropped."
    return 1
  if csv then
    IO.println "model,endpoint,arm,observed,predicted,error"
  else
    IO.println "Retrospective group-level tests. The liver and Matsuda models have different training sets."
    IO.println s!"Fructose liver calibration, Sobrecases +{fmt fitTarget}% relative change. Model +{fmt fitted.predicted}%, effective retention {fmt fitted.model.retention} of unassigned captured carbon."
    IO.println "Liver fat change (percentage points) | observed | legacy | matched | tracer | +matrix | +adaptation | +retention"
  for p in protocols, i in [:protocols.length] do
    let some y := outcome p.id | do
      IO.eprintln s!"The observed liver-fat change for {p.id} is missing."
      return 1
    let some ys := fs.mapM (fun x => x.liver[i]?) | do
      IO.eprintln s!"A liver-fat forecast for {p.id} is missing."
      return 1
    if csv then
      for f in fs, x in ys do
        IO.println s!"{f.name},liver_pp,{p.id},{precise y},{precise x},{precise (x-y)}"
    else
      IO.println (s!"{p.id} | {precise y} | " ++ String.intercalate " | " (ys.map precise))
  if !csv then
    IO.println "\nAbsolute error, liver pp | fructose | glucose | HFCS mean (3 doses) | five-arm mean"
  for f in fs do
    let some v := score f | do
      IO.eprintln s!"Cannot score the held-out liver and Matsuda forecasts for {f.name}."
      return 1
    if !csv then
      IO.println s!"{f.name} | {precise v.fructoseAE} | {precise v.glucoseAE} | {precise v.hfcsMAE} | {precise v.liverMAE}"
  if !csv then
    IO.println "\nMatsuda change, HFCS-trained readout | orange juice | sucrose | contrast | test MAE"
    IO.println "Observed pilot | -0.4000 | -1.0000 | +0.6000 | between-group p = 0.53"
  for f in fs do
    let some v := score f | do
      IO.eprintln s!"Cannot score the held-out liver and Matsuda forecasts for {f.name}."
      return 1
    if csv then
      for (label,y,x) in [("OJ",Drinks.Pilot.orangeMatsuda,f.oj),
          ("sucrose",Drinks.Pilot.sucroseMatsuda,f.sucroseChange)] do
        IO.println s!"{f.name},matsuda,{label},{precise y},{precise x},{precise (x-y)}"
    else
      IO.println s!"{f.name} | {precise f.oj} | {precise f.sucroseChange} | {precise (f.oj-f.sucroseChange)} | {precise v.matsudaMAE}"
  if !csv then
    let some total := previousJuice .total | do
      IO.eprintln "Cannot score the previous dose-only juice model against Matsuda observations."
      return 1
    let some glucoseError := previousJuice .glucose | do
      IO.eprintln "Cannot score the previous glucose-only juice model against Matsuda observations."
      return 1
    IO.println s!"Previous dose-only MAE {precise total}. Previous glucose-only MAE {precise glucoseError}."
    IO.println "HFCS is held out for liver fat only. No direct orange juice vs HFCS clinical comparison."
    let some alt := protocols.mapM (partialCompensation fitted.model) | do
      IO.eprintln "Cannot simulate liver fat on the alternate half-surplus schedule."
      return 1
    IO.println ("Alternate schedule, half as many surplus days, liver predictions in row order: " ++
      String.intercalate ", " (alt.map precise))
    let some oldIso := maintenance original | do
      IO.eprintln "Cannot simulate the Johnston isocaloric stress test with the original model."
      return 1
    let some newIso := maintenance fitted.model | do
      IO.eprintln "Cannot simulate the Johnston isocaloric stress test with the fitted model."
      return 1
    IO.println "Johnston isocaloric stress test (fructose, glucose), liver change in percentage points"
    IO.println s!"  observed {maintenanceObserved.map fmt} | prior {oldIso.map fmt} | fitted {newIso.map fmt}"
    let some oldRise := relativeLiver original trainingPlan | do
      IO.eprintln "Cannot simulate liver fat on the Lê +35% feeding protocol with the original model."
      return 1
    IO.println s!"Lê +35% feeding stress test, relative change. Reported {leObserved.map fmt}%, prior {fmt oldRise}%, fitted {fmt fitted.predicted}%."
    IO.println "Protocol approximations and failures are documented in docs/TRANSFER.md."
  return 0

def preparation (prod : Product) (grams : Rat) (s : Matrix.Sensitivity) : IO UInt32 := do
  let p := prod.processing
  if grams ≤ 0 || s.gastricHalfTime.getD 1 ≤ 0 || s.fiberPerGram < 0 || s.hesperidinPer100Mg < 0 then
    IO.eprintln "Require positive carbohydrate and half-time, and nonnegative sensitivity coefficients."
    return 1
  if (s.fiberPerGram > 0 && p.fiberGrams.isNone) ||
      (s.hesperidinPer100Mg > 0 && p.hesperidinMg.isNone) then
    IO.eprintln "Cannot apply a nonzero coefficient to an unreported serving quantity."
    return 1
  let yesNo := fun v : Option Bool => match v with
    | none => "unknown" | some true => "yes" | some false => "no"
  let amount := fun v : Option Rat => (v.map number).getD "unknown"
  let a := Matrix.absorbWith s p grams
  let pulp := match p.pulp with
    | none => "unknown"
    | some .light => "light"
    | some .absent => "absent"
    | some .present => "present"
  let origin := if p.source.isEmpty then "Illustrative preparation" else p.source
  IO.println s!"{prod.id} · {origin}"
  IO.println s!"Pulp {pulp}, enzyme-treated pomace {yesNo p.enzymeTreatedPomace}, pomace fiber {amount p.pomaceFiberGrams} g."
  IO.println s!"Strained {yesNo p.strained}, pasteurized {yesNo p.thermalPasteurized}, high pressure {yesNo p.highPressureProcessed}, concentrated {yesNo p.concentrated}, reconstituted {yesNo p.reconstituted}."
  IO.println s!"Reference serving fiber {amount p.fiberGrams} g, hesperidin {amount p.hesperidinMg} mg, narirutin {amount p.narirutinMg} mg."
  IO.println s!"Modeled carbohydrate delivery from {number grams} g. Four 30-minute bins (g): {a.bins.map fmt}"
  IO.println s!"Remaining at 120 min: stomach {fmt a.remaining.stomach} g, intestine {fmt a.remaining.intestine} g."
  IO.println "Unidentified processing effects are neutral. Reference fiber and flavanone amounts are fixed per serving."
  return 0

open NutriForm.Validation.Flavanone in
def matrixReport : IO UInt32 := do
  IO.println Matrix.summary
  IO.println "Exploratory follow-up. Kerimi diluted juice fit, García-Conesa test, peak differences in mg/dL."
  for row in checks do
    let some value := byConcentration row.mg row.ml | do
      IO.eprintln s!"Cannot compute a concentration-based effect for {row.label}. Check the dose and volume."
      return 1
    IO.println s!"{row.label} | observed {fmt row.observed} | concentration model {fmt value} | amount model {fmt (byAmount row.mg)}"
  let some zero := mae (fun _ => some 0) | do
    IO.eprintln "Cannot score the shared liquid curve against the citrus assay."
    return 1
  let some conc := mae (fun x => byConcentration x.mg x.ml) | do
    IO.eprintln "Cannot score the concentration model against the citrus assay."
    return 1
  let some amount := mae (fun x => some (byAmount x.mg)) | do
    IO.eprintln "Cannot score the amount model against the citrus assay."
    return 1
  IO.println s!"MAE: shared liquid curve {fmt zero} | concentration {fmt conc} | amount {fmt amount}."
  IO.println "Post hoc sensitivity check only. No causal effect of pasteurization, pressure or hesperidin is identified."
  return 0

def activity : String → Option Context.Activity
  | "sitting" => some .sitting
  | "walk" => some .walk
  | "brisk" => some .brisk
  | "resistance" => some .resistance
  | "cycle" => some .cycle
  | _ => none

def course (prod : Product) (grams : Rat) (mode : Drinks.Mode) (days : Nat)
    (session : Context.Session) (rest : Nat) : IO UInt32 := do
  let some fitted := best.get | do
    IO.eprintln "Cannot calibrate fructose retention for this drink scenario."
    return 1
  let intervention : Integration.Day := {food := prod.food {}, grams, session, mode}
  let recovery : Integration.Day := {food := prod.food {}, grams := 0, session := quiet}
  if days == 0 || grams ≤ 0 || (mode == .replace && grams > 250) then
    IO.eprintln "Require a positive dose and day count. Maximum replacement is 250 g/day."
    return 1
  IO.println s!"{prod.id} · {number grams} g/day available carbohydrate in 3 servings. Net {fmt intervention.net} kcal/day."
  IO.println "Synthetic comparison. Recovery removes the drink and session and restores 8.5 h in bed."
  IO.println "Day | phase | insulin pmol/L | hepatic lipid Δ% | glycogen kcal | debt h | exercise residual | fitness | surplus memory | balance residual kcal"
  let mut state := initial
  let mut net : Rat := 0
  for i in [:days+rest] do
    let x := if i < days then intervention else recovery
    let some next := day fitted.model state x | do
      IO.eprintln s!"Invalid input or exhausted store on day {i+1}."
      return 1
    state := next
    net := net + x.net
    let b := state.body
    let m := state.memory
    let phase := if i < days then "feeding" else "recovery"
    IO.println s!"{i+1} | {phase} | {fmt b.tissue.insulin} | {fmt (Feeding.liverChange b.tissue.lipid)} | {fmt b.tissue.glycogen} | {fmt m.sleepDebt} | {fmt m.residual} | {fmt m.fitness} | {fmt m.surplus} | {b.total-initial.body.total-net}"
  IO.println "Transient pools are included. This is a scenario with unvalidated assumptions."
  return 0

def main (args : List String) : IO UInt32 := do
  match args with
  | ["validate", "sugars"] => verify false
  | ["validate", "sugars", "csv"] => verify true
  | ["adapt"] => IO.println Adaptation.summary; IO.println Adaptation.demo; return 0
  | ["matrix"] => matrixReport
  | ["fructose"] => IO.println Fructose.summary; return 0
  | ["fructose",arg] =>
    let some g := parseRat arg | invalid
    let some f := Fructose.route g | do
      IO.eprintln "Fructose grams must be nonnegative."
      return 1
    IO.println s!"First-pass splanchnic capture {fmt f.firstPass} g, escape {fmt f.systemicFructose} g."
    IO.println s!"Carbohydrate equivalents (g): glucose {fmt f.glucose}, glycogen {fmt f.glycogen}, lactate {fmt f.lactate}, lipid {fmt f.lipid}, other {fmt f.other}."
    IO.println s!"Total {number f.total} g. Capture and escape are overlapping annotations."
    return 0
  | "process" :: id :: dose :: opts =>
    let some prod := products.find? (fun p => p.id == id) | invalid
    let some g := parseRat dose | invalid
    match opts with
    | [] => preparation prod g {}
    | [a,b,c] =>
      let some [h,f,z] := [a,b,c].mapM parseRat | invalid
      preparation prod g ⟨some h,f,z⟩
    | _ => invalid
  | "course" :: id :: dose :: mode :: duration :: opts =>
    let some prod := products.find? (fun p => p.id == id) | invalid
    let some g := parseRat dose | invalid
    let some n := duration.toNat? | invalid
    let some m := (match mode with
      | "add" => some Drinks.Mode.add | "replace" => some .replace | _ => none) | invalid
    match opts with
    | [] => course prod g m n quiet 0
    | [kind,mins,kg,sleep,rest] =>
      let some a := activity kind | invalid
      let some [t,w,h] := [mins,kg,sleep].mapM parseRat | invalid
      let some k := rest.toNat? | invalid
      course prod g m n ⟨a,t,w,h,1/2⟩ k
    | _ => invalid
  | _ => invalid

end CLI.IR.Pathways
