module
public import NutriForm.CLI.Pathways
public import NutriForm.Validation.KineticTransfer
public import NutriForm.Validation.Jackknife
public import NutriForm.Validation.Uncertainty
public import NutriForm.Validation.FiberKinetics
public import NutriForm.Validation.Factorial

@[expose] public section
namespace CLI.IR.Mechanisms
open NutriForm NutriForm.Validation Calibration Uncertainty Pathways

def usage := "nutriform ir validate mechanisms [dose|fiber|factorial|uncertainty|transfer|csv]\n" ++
  "nutriform ir kinetics PRODUCT GRAMS_PER_DAY add|replace DAYS [GASTRIC_SHARE [VISCOSITY_CP]]"

def label (s : Spec) : String :=
  let name := match s.shape with
    | .additive => "linear"
    | .product => "G×F"
    | .separate k => s!"separate K={fmt (25*k)}%"
    | .shared k => s!"shared K={fmt (25*k)}%"
  name ++ if s.weighted then " WLS" else " OLS"

def describe (a : Estimate) := s!"{precise a.center} ± {precise a.se}"

def primaryLine (s : Spec) : Option String := do
  let a ← evaluate s price
  let b ← evaluate s german
  let c ← contrast s (Interactions.orange false) (Interactions.exposure .sucrose)
  return s!"{label s} | {precise (← cv s)} | {precise (← mae a)} | {precise (← mae b)} | {describe c}"

def sensitivityLine (rho : Rat) : Option String := do
  let s ← tune .separate rho
  let gap ← contrast s (Interactions.orange false) (Interactions.exposure .sucrose)
  let altGap ← contrast s (Interactions.orange true) (Interactions.exposure .sucrose)
  let alt ← evaluate s (german.map fun r => if r.dose == germanJuice then {r with dose := alternateGerman} else r)
  let pat := FirstHour.nonlinear 18 22 rho
  let le := FirstHour.nonlinear HFCSInteraction.le.glucoseGrams HFCSInteraction.le.fructoseGrams rho
  return s!"{fmt rho} | {label s} | {describe gap} | {describe altGap} | {precise (← mae alt)} | {fmt pat.se} | {fmt le.se}"

def uncertainty : Thunk (Option String) := Thunk.mk fun _ => do
  let lines ← (← primary (1/2)).mapM primaryLine
  let acute ← FirstHour.rows (1/2)
  let checks ← ([0,1/2,9/10] : List Rat).mapM sensitivityLine
  let summary := acute.map fun (name,r) =>
    s!"{r.study} | {name} | {fmt r.observed} | {describe r.fitted} | {fmt r.error}"
  return String.intercalate "\n" ([
    "Conditional calibration uncertainty, estimate ± one standard error at assumed correlation 0.5.",
    "Matsuda change, seven Davis arms. OLS uses equal weights, WLS uses inverse change variances.",
    "Model | training leave-one-arm-out MSE | Price MAE | Hohenheim MAE | Price predicted OJ−sucrose"
    ] ++ lines ++ [
    "Price observed gap +0.60. All sugar-only rules predict zero timing gap in Hohenheim (observed +0.96).",
    "HFCS signed glucose iAUC, mmol·min/L | model | figure estimate | fitted mean ± SE | error"
    ] ++ summary ++ [
    "Correlation | refitted rule | Price gap | gap counting oligos as glucose | alternate Hohenheim MAE | Patterson SE | Le SE"
    ] ++ checks ++ [
    "Ranges condition on the chosen shapes. They omit external-study variation, reading error and model selection.",
    ← Jackknife.summary])

def transfer : Thunk (Option String) := Thunk.mk fun _ => do
  let results ← KineticTransfer.forecasts.get
  let lines ← results.mapM fun (b,f) => do
    let r ← Sugar.score f
    let xs := [b.model.retention,b.predicted,r.fructoseAE,r.glucoseAE,r.hfcsMAE,r.liverMAE,r.matsudaMAE]
    return f.name ++ " | " ++ String.intercalate " | " (xs.map precise)
  return String.intercalate "\n" ([
    "Six-hour model, same training protocol for each variant. Sobrecases relative liver target +16%.",
    "Variant | retention | fit % | fructose error | glucose error | HFCS MAE | all liver MAE (pp) | Price MAE (Matsuda)"
    ] ++ lines ++ ["Davis HFCS is excluded for liver fat and used for the separate Matsuda readout.",
      "No measured pomace intervention in these protocols. Ordinary pulp has no fitted viscosity change."])

def csvLine (endpoint name : String) (rho : Rat) (r : Score) : String :=
  let width := 196/100 * r.fitted.se
  String.intercalate "," [endpoint,r.study,r.arm,name,fmt rho,precise r.observed,
    precise r.fitted.center,precise r.error,precise r.fitted.se,
    precise (r.fitted.center-width),precise (r.fitted.center+width)]

def csv : Thunk (Option String) := Thunk.mk fun _ => do
  let blocks ← ([0,1/2,9/10] : List Rat).mapM fun rho => do
    let specs ← primary rho
    let ms ← specs.mapM fun s => do
      return (← matsudaRows s).map (csvLine "matsuda_change" (label s) rho)
    let acute ← FirstHour.rows rho
    return ms.flatten ++ acute.map fun (name,r) => csvLine "iauc60_mmol_min_L" name rho r
  return String.intercalate "\n" (["endpoint,study,arm,model,assumed_rho,observed,predicted,absolute_error,conditional_se,minus_1.96se,plus_1.96se"] ++ blocks.flatten)

def invalid : IO UInt32 := do IO.eprintln usage; return 2

def report (args : List String) : IO UInt32 := do
  unless [[],["dose"],["fiber"],["factorial"],["uncertainty"],["transfer"],["csv"]].contains args do
    return ← invalid
  let checked (out : Option String) (msg : String) : Except String String :=
    match out with
    | some text => .ok text
    | none => .error msg
  let render : Except String String := do
    let transferReport := fun () =>
      checked transfer.get "Cannot build the kinetics transfer report. Check the Sobrecases calibration and excluded liver-fat and Matsuda protocols."
    let uncertaintyReport := fun () =>
      checked uncertainty.get "Cannot build the uncertainty report. Check the Davis arms, first-hour glucose estimates and leave-one-arm-out fits."
    match args with
    | ["dose"] => pure DoseResponse.summary
    | ["fiber"] => pure FiberKinetics.summary
    | ["factorial"] => pure Factorial.summary
    | ["uncertainty"] => uncertaintyReport ()
    | ["transfer"] => transferReport ()
    | ["csv"] =>
      checked csv.get "Cannot export the mechanisms CSV. Check the Matsuda and first-hour glucose fits for correlations 0, 0.5 and 0.9."
    | _ =>
      return String.intercalate "\n\n" [← transferReport (),DoseResponse.summary,FiberKinetics.summary,
        Factorial.summary,← uncertaintyReport ()]
  match render with
  | .error msg =>
    IO.eprintln msg
    return 1
  | .ok output => IO.println output
  return 0

open Insulin.Integration in
def runCourse (args : List String) : IO UInt32 := do
  let id :: dose :: mode :: duration :: opts := args | invalid
  let some prod := products.find? (·.id == id) | invalid
  let some grams := parseRat dose | invalid
  let some n := duration.toNat? | invalid
  let some mode := (match mode with
    | "add" => some Insulin.Drinks.Mode.add | "replace" => some .replace | _ => none) | invalid
  let some params := opts.mapM parseRat | invalid
  let some (share,cp) := (match params with
    | [] => some (1/2,none)
    | [a] => some (a,none)
    | [a,b] => some (a,some b)
    | _ => none) | invalid
  if n == 0 || grams ≤ 0 || (mode == .replace && grams > 250) ||
      share < 0 || share > 1 || cp.any (· < 0) then invalid else
  let settings : Insulin.FiberKinetics.Settings :=
    ⟨share,cp.map Insulin.FiberKinetics.viscosityIndex⟩
  let some d := KineticTransfer.prepare ⟨true,some settings⟩ prod grams | do
    IO.eprintln s!"Cannot prepare {grams} g/day of {id} with the supplied fiber and viscosity settings."
    return 1
  let d := {d with mode}
  let some fit := KineticTransfer.calibrate {} | do
    IO.eprintln "Cannot calibrate the drink absorption and liver response model."
    return 1
  let bins := Insulin.FiberKinetics.absorb settings prod.processing ((grams-d.unabsorbed)/3)
  IO.println s!"{prod.id} {fmt grams} g/day split three ways. Estimated unabsorbed fructose {precise d.unabsorbed} g/day."
  IO.println s!"Per serving, 30 min bins (g) {String.intercalate " / " (bins.bins.map precise)}. Stomach {precise bins.remaining.stomach}, intestine {precise bins.remaining.intestine} at two hours."
  IO.println "Scenario only. Added viscosity uses the oat assay scale. Unabsorbed energy excludes colonic salvage."
  IO.println "Day | liver Δ% | glycogen kcal | unabsorbed kcal cumulative | energy residual kcal"
  let mut state := initial
  for i in [:n] do
    let some t := day fit.model state d | do
      IO.eprintln s!"Infeasible state on day {i+1}."
      return 1
    state := t
    let residual := state.body.total - initial.body.total - (i+1 : Nat)*d.net
    IO.println s!"{i+1} | {precise (Insulin.Feeding.liverChange t.body.tissue.lipid)} | {fmt t.body.tissue.glycogen} | {precise (4*(i+1 : Nat)*d.unabsorbed)} | {residual}"
  return 0
end CLI.IR.Mechanisms
