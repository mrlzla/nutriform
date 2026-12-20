module
public import NutriForm.Paths

/-! Published two-week diet arm means from Wang et al. (2026), with a
reconciliation against the separately published pooled means. -/

public section
namespace NutriForm.Validation.CausalLipids

private structure Arm where
  n : Nat
  baseline : Nat
  followup : Nat

private def Arm.change (arm : Arm) : Int := (arm.followup : Int) - arm.baseline

private structure Endpoint where
  name : String
  unit : String
  lowCalorie : Arm
  lowCarbohydrate : Arm
  interactionP : Nat
  pooled : Option Arm

private def arm (count pre post : String) : Option Arm := do
  let n ← count.toNat?
  let baseline ← pre.toNat?
  let followup ← post.toNat?
  guard (n > 0 && baseline > 0 && followup > 0)
  return ⟨n, baseline, followup⟩

private def inputHeader := "endpoint\tunit\tlow_calorie_n\tlow_carbohydrate_n\tlow_calorie_baseline_tenths\tlow_calorie_followup_tenths\tlow_carbohydrate_baseline_tenths\tlow_carbohydrate_followup_tenths\tinteraction_p_thousandths\tpooled_n\tpooled_baseline_tenths\tpooled_followup_tenths"

private def fields : List (String × String) :=
  [("hepatic_triglycerides", "percent"), ("fasting_glucose", "mmol/L"),
   ("fasting_insulin", "uU/mL"), ("homa_ir", "index"), ("body_weight", "kg"),
   ("fat_mass", "kg"), ("visceral_fat_score", "score")]

private def parse (line : String) : Option Endpoint := do
  let [name, unit, calN, carbN, calPre, calPost, carbPre, carbPost, p, allN, allPre, allPost] :=
    line.splitOn "\t" | none
  let cal ← arm calN calPre calPost
  let carb ← arm carbN carbPre carbPost
  let assaySubset := name == "fasting_insulin" || name == "homa_ir"
  let (expectedCal, expectedCarb) := if assaySubset then (19, 22) else (23, 24)
  guard (cal.n == expectedCal && carb.n == expectedCarb)
  let p ← p.toNat?
  guard (p ≤ 1000)
  let pooled ← if name == "visceral_fat_score" then do
      guard (allN == "NA" && allPre == "NA" && allPost == "NA")
      pure none
    else do
      let values ← arm allN allPre allPost
      guard (values.n == cal.n + carb.n)
      pure (some values)
  return ⟨name, unit, cal, carb, p, pooled⟩

private def tenths (n : Int) : String :=
  let sign := if n < 0 then "-" else ""
  s!"{sign}{n.natAbs / 10}.{n.natAbs % 10}"

private def pValue (n : Nat) : String :=
  s!"{n / 1000}.{(n / 100) % 10}{(n / 10) % 10}{n % 10}"

private def contrastRow (row : Endpoint) : String :=
  let cal := row.lowCalorie
  let carb := row.lowCarbohydrate
  String.intercalate "," [row.name, row.unit, toString cal.n, toString carb.n,
    tenths cal.baseline, tenths cal.followup, tenths carb.baseline, tenths carb.followup,
    tenths cal.change, tenths carb.change, tenths (carb.change - cal.change), pValue row.interactionP]

private def weightedTotal (row : Endpoint) (visit : Arm → Nat) : Nat :=
  row.lowCalorie.n * visit row.lowCalorie + row.lowCarbohydrate.n * visit row.lowCarbohydrate

/-- Each printed mean has a half-tenth rounding tolerance. The difference
between the pooled mean and reweighted rounded arm means can be one tenth. -/
private def agreesWithinRounding (total overall count : Nat) : Bool :=
  ((total : Int) - (overall * count : Nat)).natAbs ≤ count

private def auditRow (row : Endpoint) : String :=
  let label := row.name ++ "," ++ row.unit ++ ","
  match row.pooled with
  | none => label ++ "NA,NA,NA,NA,NA,unavailable,unavailable"
  | some all =>
    let pre := weightedTotal row Arm.baseline
    let post := weightedTotal row Arm.followup
    let weightedMean total := toString (Float.ofNat total / (10 * Float.ofNat all.n))
    let check total overall := if agreesWithinRounding total overall all.n then "compatible" else "discordant"
    label ++ String.intercalate "," [toString all.n, weightedMean pre, tenths all.baseline,
      weightedMean post, tenths all.followup, check pre all.baseline, check post all.followup]

private def contrastHeader := "endpoint,unit,low_calorie_n,low_carbohydrate_n,low_calorie_baseline,low_calorie_followup,low_carbohydrate_baseline,low_carbohydrate_followup,low_calorie_change,low_carbohydrate_change,low_carbohydrate_minus_low_calorie_change,interaction_p"
private def auditHeader := "endpoint,unit,pooled_n,reweighted_arm_baseline,published_pooled_baseline,reweighted_arm_followup,published_pooled_followup,baseline_check,followup_check"

def tables : IO (List String × List String) := do
  let input ← IO.FS.readFile (← NutriForm.Paths.data "build/causal-lipids/wang.tsv")
  let header :: lines := (input.splitOn "\n").filter (!·.isEmpty) | throw (IO.userError "Missing Wang source data")
  unless header == inputHeader do
    throw (IO.userError "Unexpected Wang table header")
  let some rows := lines.mapM parse | throw (IO.userError "Invalid Wang endpoint or visit data")
  unless rows.map (fun row => (row.name, row.unit)) == fields do
    throw (IO.userError "Unexpected Wang endpoint coverage")
  return (contrastHeader :: rows.map contrastRow, auditHeader :: rows.map auditRow)

def run : IO UInt32 := do
  let (contrasts,audit) ← tables
  NutriForm.Paths.writeReport "causal-lipids-wang.csv" (String.intercalate "\n" contrasts ++ "\n")
  NutriForm.Paths.writeReport "causal-lipids-wang-audit.csv" (String.intercalate "\n" audit ++ "\n")
  return 0

end NutriForm.Validation.CausalLipids
