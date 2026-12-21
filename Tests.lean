import NutriForm

open NutriForm

-- The CLI and the kernel use the very same checker.
example : check Glucose.baseline 50 = .undetermined := by decide +kernel
example : check Glucose.measured 50 = .entailed := by decide +kernel
example : check Glucose.measured 60 = .undetermined := by decide +kernel
example : check Glucose.measured 61 = .refuted := by decide +kernel
example : check ⟨75, 76, 10⟩ 0 = .inconsistent := by decide +kernel
example : check ⟨75, 15, -1⟩ 0 = .inconsistent := by decide +kernel
example : check ⟨75, -1, 0⟩ 0 = .inconsistent := by decide +kernel
example : check ⟨-1, 0, 0⟩ 0 = .inconsistent := by decide +kernel
example : check ⟨0, 0, 0⟩ 0 = .entailed := by decide +kernel
example : check ⟨3, 1/2, 2⟩ (1/2) = .entailed := by decide +kernel
example : ¬ Feasible Glucose.measured 49 := by
  rw [feasible_iff]
  unfold Observation.valid
  decide +kernel

example : Transit.run 75 [⟨35, 20⟩, ⟨25, 30⟩] = some ⟨15, 10, 50⟩ := by decide +kernel
example : Transit.run 75 [⟨35, 20⟩, ⟨25, 41⟩] = none := by decide +kernel
example : Transit.run 75 [⟨76, 0⟩] = none := by decide +kernel
example : Transit.run 75 [⟨0, -1⟩] = none := by decide +kernel
example : Transit.run (-1) [] = none := by decide +kernel
example : Transit.run 0 [] = some ⟨0, 0, 0⟩ := by decide +kernel

example : Hall2015.checkDirection 35 = .refuted := by decide +kernel
example : Hall2015.checkDirection 36 = .undetermined := by decide +kernel
example : Hall2015.checkDirection (-1) = .inconsistent := by decide +kernel

#guard CLI.parseRat "-0.25" == some (-1/4)
#guard CLI.parseRat "01.005" == some (201/200)
#guard CLI.parseRat "150/2" == some 75
#guard CLI.parseRat "1/0" == none
#guard CLI.parseRat "1/-2" == none
#guard CLI.parseRat "1.5.0" == none
#guard CLI.parseRat "75g" == none
#guard CLI.parseRat "" == none

#guard [1.0, 0.5, 0.000148939018164698, 1e-5, 123456789012345.0, -2.5, 0.0].mapM
    (Validation.formatG ·) ==
  some ["1", "0.5", "0.000148939018165", "1e-05", "1.23456789012e+14", "-2.5", "0"]

-- NIST FIPS 180-4 examples for the byte-array SHA-256.
#guard Hash.hexDigest "abc".toUTF8 ==
  "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
#guard Hash.hexDigest "".toUTF8 ==
  "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
#guard Hash.hexDigest "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".toUTF8 ==
  "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"

-- The byte-array version agrees with the cslib-frontier specification on every length
-- through two padding boundaries.
#guard (List.range 130).all fun n =>
  let bytes := ByteArray.mk ((Array.range n).map fun i => ((i*37+11) % 256).toUInt8)
  (Hash.sha256 bytes).toList.map (·.toNat) ==
    (Hash.SHA256Spec.sha256Bytes (bytes.toList.map fun b =>
      (⟨b.toNat % 256, Nat.lt_of_lt_of_le (Nat.mod_lt _ (by decide)) (by decide)⟩ : Hash.SHA256Spec.Byte))).map (·.val)

example : Feasible Glucose.measured 50 := by
  rw [← show Glucose.measured.lower = 50 by decide +kernel]
  exact (endpoints Glucose.measured (by decide +kernel)).1

example : Feasible Glucose.measured 60 := by
  rw [← show Glucose.measured.upper = 60 by decide +kernel]
  exact (endpoints Glucose.measured (by decide +kernel)).2

-- Formal counterexample and exact boundaries for loss and carbohydrate discrepancy.
example : Hall.refutes Hall.experiments = true := by decide +kernel
example : Hall.refutes (Hall.experiments.drop 1) = false := by decide +kernel
example : Hall.robust 77 2 = true := by decide +kernel
example : Hall.robust (463/6) 2 = false := by decide +kernel
example : Hall.robust 77 (201/100) = false := by decide +kernel
example : Hall.robust 0 (-1) = false := by decide +kernel

open Evidence
#guard records.all Record.valid
#guard (records.map Record.id).eraseDups.length == records.length
#guard topics.map (fun t => (forTopic t).length) == [5, 3, 3, 7, 2, 4, 2]
#guard topics.all (fun t => t.matches.isEmpty)
#guard records.all fun r => matching records ⟨r.scope, .displayed, 0⟩ == [r]

private def result (id : String) (target : Target) (t : Rat) : Option (Sum Gap Verdict) := do
  let r ← records.find? (fun row => row.id == id)
  return match assess r ⟨r.scope, target, t⟩ with
    | .error g => .inl g
    | .ok v => .inr v

#guard result "kanwu" .randomizedReport 0 == some (.inr .refuted)
#guard result "pufa-sfa" .confidenceRange 0 == some (.inr .refuted)
#guard result "cv-events" .confidenceRange 1 == some (.inr .refuted)
#guard result "cv-death" .confidenceRange 1 == some (.inr .undetermined)
#guard result "scc-count" .confidenceRange 1 == some (.inr .refuted)
#guard result "scc-first" .confidenceRange 1 == some (.inr .undetermined)
#guard result "meat-total" .randomizedReport 1 == some (.inl .observational)
#guard result "red-low" .randomizedReport 0 == some (.inr .entailed)
#guard result "twins-ldl" (.sensitivity (139/10)) 0 == some (.inr .undetermined)
#guard result "twins-ldl" (.sensitivity 13) 0 == some (.inr .refuted)
#guard result "pounds-fat" .displayed 0 == some (.inr .entailed)
#guard result "keto-tg" .confidenceRange 0 == some (.inl .noInterval)
#guard result "keto-ldl" (.sensitivity (-1)) 0 == some (.inl .negativeError)
#guard result "keto-ldl" .displayed 0 == some (.inr .entailed)
#guard result "keto-tg" .displayed 0 == some (.inr .refuted)
#guard result "cv-events" (.sensitivity 2) 0 == some (.inr .entailed)
#guard result "absent" .displayed 0 == none
#guard !(Record.valid { ketoLDL with ci95 := some ⟨20,30⟩ })
#guard !(Record.valid { ketoLDL with scope := {ketoLDL.scope with scale := .riskRatio} })
#guard (match assess ketoLDL ⟨ketoTG.scope, .displayed, 0⟩ with
        | .error .scopeMismatch => true | _ => false)
#guard (match assess ketoLDL ⟨{ketoLDL.scope with duration := "10 years"}, .displayed, 0⟩ with
        | .error .scopeMismatch => true | _ => false)
#guard CLI.number (-52/10) == "-5.2"
#guard CLI.number (3/100) == "0.03"
#guard CLI.number (463/6) == "463/6"

example : UV.constantDose 2 3 = 9 := by decide +kernel
private def weights : OutcomeTradeoff.Weights := ⟨1, 2, by decide, by decide⟩
example : weights.displayedScoreContrast = -7 := by decide +kernel
example : weights.range 1 3 = ⟨-14,0⟩ := by decide +kernel

example : Hall.commonRange 60 65 = ⟨523, 523⟩ := by decide +kernel
example : (Hall.commonRange 60 64).upper < (Hall.commonRange 60 64).lower := by decide +kernel

namespace InsulinTests
open NutriForm.Insulin

def day : Day := ⟨2500, 2000⟩
def cut : Day := ⟨1500, 2000⟩
def stores : Storage := ⟨2000, 400⟩

example : period stores empty day 6 = some ⟨2000,1000⟩ := by decide +kernel
example : period stores empty day 0 = some empty := by decide +kernel
example : run stores empty [(day,6), (cut,3)] = some ⟨1500,0⟩ := by decide +kernel
example : run stores empty [(day,6), (cut,7)] = none := by decide +kernel
example : run stores empty [(day,6), (cut,6)] = some empty := by decide +kernel
example : period stores empty ⟨-1,0⟩ 0 = none := by decide +kernel
example : run stores ⟨2100,0⟩ [] = none := by decide +kernel
example : step ⟨1,1/3⟩ empty ⟨1/2,0⟩ = some ⟨1/3,1/6⟩ := by decide +kernel
example : period ⟨0,400⟩ empty day 4 = some ⟨0,2000⟩ := by decide +kernel
example : period ⟨4000,500⟩ empty day 6 = some ⟨3000,0⟩ := by decide +kernel
example : period stores empty day 6 = run stores empty (List.replicate 6 (day,1)) := by
  decide +kernel
example : (simulate illustration .overflow empty [(day,6)] 40).map Probe.k =
    some ⟨58,165/2⟩ := by decide +kernel
example : (simulate illustration .total empty [(day,6)] 40).map Probe.k =
    some ⟨116,275/2⟩ := by decide +kernel
example : (simulate illustration .none empty [(day,6)] 40).map Probe.k =
    some referenceK := by decide +kernel
example : (simulate illustration .overflow empty [(day,6),(cut,2)] 40).map Probe.k =
    some referenceK := by decide +kernel
example : shift referenceK ⟨1,0⟩ 1000 = ⟨58,55⟩ := by decide +kernel
example : shift referenceK ⟨0,1⟩ 1000 = ⟨29,110⟩ := by decide +kernel
example : (Buffer.mk 800 30 30).limit = 400 := by decide +kernel
example : (Buffer.mk 800 90 30).limit = 200 := by decide +kernel
example : withBuffer illustration ⟨800,0,30⟩ = none := by decide +kernel
example : probe illustration .none empty (-1) = none := by decide +kernel
example : probe {illustration with referenceK := ⟨0,55⟩} .none empty 1 = none := by decide +kernel
example : probe {illustration with gain := ⟨-1,0⟩} .total empty 1 = none := by decide +kernel
example : response illustration.fluxScale referenceK 0 = ⟨2,1⟩ := by decide +kernel
example : (response illustration.fluxScale referenceK 58).production = 0 := by decide +kernel
example : (response illustration.fluxScale referenceK 55).disposal = 23/4 := by decide +kernel
example : Brons.robust 25 6 = true := by decide +kernel
example : Brons.robust 26 6 = false := by decide +kernel
example : Brons.robust 25 (601/100) = false := by decide +kernel
example : Brons.robust 0 (-1) = false := by decide +kernel
example : Brons.requiredShift = 217/157 := by decide +kernel
#guard CLI.IR.fmt (1/3) == "0.33"
#guard CLI.IR.fmt (-1/200) == "-0.01"
#guard CLI.IR.fmt 0 == "0.00"
end InsulinTests

namespace FeedingTests
open NutriForm.Insulin.Feeding

def packet : Packet := ⟨50,10,20,0⟩
def test (p : Packet) (e : Rat) (n : Nat) :=
  feed pancreas equalLiver baseline p e n 40

example : packet.energy = 470 := by decide +kernel
example : (test packet 100 7).map (fun x => x.pools.total - baseline.total) = some 700 := by
  decide +kernel
example : (test packet 0 7).map (fun x => x.pools.total) = some baseline.total := by decide +kernel
example : (test packet 100 0).map Result.pools = some baseline := by decide +kernel
example : (test packet 100 7).map (fun x => x.pools.liver) = some 607 := by decide +kernel
example : test packet 471 7 = none := by decide +kernel
example : test packet (-1) 7 = none := by decide +kernel
example : test ⟨0,0,0,0⟩ 0 1 = none := by decide +kernel
example : test ⟨-1,2,3,0⟩ 0 1 = none := by decide +kernel
example : feed {pancreas with clearance := 0} equalLiver baseline packet 100 7 40 = none := by
  decide +kernel
example : feed pancreas {equalLiver with tilt := 2} baseline packet 100 7 40 = none := by
  decide +kernel
example : feed pancreas equalLiver baseline packet 100 7 (-1) = none := by decide +kernel
example : feed pancreas equalLiver ⟨0,0,0⟩ packet 0 7 40 = none := by decide +kernel
example : lipolysis 200 106 = 100 := by decide +kernel
example : pancreas.insulin (Arm.glucose.packet 500) = 212 := by decide +kernel
example : Luukkonen.fitted 2 = none := by decide +kernel
example : Luukkonen.commonCompatible 20 = true := by decide +kernel
example : Luukkonen.commonCompatible (1999/100) = false := by decide +kernel
example : Luukkonen.replay equalLiver = some ⟨35,35,35⟩ := by decide +kernel
example : Johnston.positive 1 1000 = some true := by decide +kernel
example : Johnston.positive (1/2) 1000 = some true := by decide +kernel
example : glucoseCutoff {equalLiver with spared := 0, dnl := 0} = none := by decide +kernel
#guard [1, (1/2 : Rat)].all fun share => Id.run do
  let some r := Luukkonen.fitted share | return false
  let some cutoff := glucoseCutoff r | return false
  return Johnston.projection share cutoff == some 0 &&
    Johnston.positive share (cutoff + 1/100) == some true &&
    Johnston.positive share (cutoff - 1/100) == some false
#guard arms.all fun a => Id.run do
  let some x := test (a.packet 600) 300 14 | return false
  return x.pools.total == baseline.total + 4200 && x.pools.liver == baseline.liver + 42
end FeedingTests

namespace FeedingTransferTests
open NutriForm.Insulin.Feeding
open Luukkonen

example : sat.energy = 1000 ∧ unsat.energy = 1000 ∧ sugars.energy = 1000 := by decide +kernel
example : (partition pancreas equalLiver (Arm.glucose.packet 600) 600).dnl = 30 := by decide +kernel
example : (partition pancreas equalLiver (Arm.sugars.packet 600) 600).dnl = 60 := by decide +kernel
example : (partition pancreas equalLiver (Arm.glucose.packet 600) 0).dnl = 0 := by decide +kernel
example : glucoseCutoff equalLiver = some (-250) := by decide +kernel

#guard [1, (1/2 : Rat)].all fun share => Id.run do
  let some r := fitted share | return false
  let some results := matched r 600 0 14 | return false
  return results.length == 4 && results.all fun (_,x) => x.pools.total == baseline.total

#guard (fitted 1).any fun r =>
  (partition pancreas r sat energy).released > 100 &&
  (partition pancreas r unsat energy).released < 100
end FeedingTransferTests

namespace DynamicsTests
open NutriForm.Insulin.Dynamics

def high : Input := fromDaily 400 (500/9) (500/9) 2000
def carbOnly : Input := fromDaily 600 0 0 2000

example : high.net = 150 := by decide +kernel
example : (carbohydrate standard reference high).insulin = 106 := by decide +kernel
example : insulinNext standard {reference with glucose := 50} > 106 := by decide +kernel
example : insulinNext standard {reference with glucose := 30} < 106 := by decide +kernel
example : insulinNext {standard with feedback := 0} {reference with glucose := 50} = 106 := by
  decide +kernel
example : hepaticExport standard 0 = 0 := by decide +kernel
example : hepaticExport standard 600 = 25 := by decide +kernel
example : hepaticExport standard 2000 = 40 := by decide +kernel
example : hepaticExport {standard with exportLimit := 0} 600 = 0 := by decide +kernel
example : step standard reference ⟨-1,0,0,0⟩ = none := by decide +kernel
example : step standard reference ⟨0,0,0,100000⟩ = none := by decide +kernel
example : run {standard with adaptation := 2} reference [] = none := by decide +kernel
example : run {standard with glycogenCap := 1000} reference [] = none := by decide +kernel
example : step standard {reference with vldl := -1} maintenance = none := by decide +kernel
example : run standard reference [] = some {state := reference} := by decide +kernel
example : (carbohydrate standard reference high).dnl = 0 := by decide +kernel
example : 0 < (carbohydrate {standard with glycogenCap := 1200} reference high).dnl :=
  by decide +kernel

#guard (run standard reference (days 14 maintenance)).any fun t =>
  t.state == reference && t.exported == 1400 && t.cleared == 1400 &&
  t.mobilized == 5600 && t.carbOx == 14000 && t.fatOx == 14000
#guard (run standard reference (days 2 carbOnly)).any fun t =>
  t.state.glycogen == standard.glycogenCap && t.dnl > 0 && t.state.total == reference.total + 800
#guard (run standard reference (days 1 ⟨0,0,0,500⟩)).any fun t =>
  t.state.glycogen < reference.glycogen && t.state.total == reference.total - 2000
#guard (run standard reference (days 1 high)).any fun t =>
  t.state.glycogen > reference.glycogen && t.state.insulin > reference.insulin &&
  t.carbOx > 1000 && t.fatOx < 1000 && t.state.total == reference.total + 600
#guard (run {standard with exportLimit := 0} reference (days 1 maintenance)).any fun t =>
  t.exported == 0 && t.state.vldl < reference.vldl && t.state.lipid.liver > reference.lipid.liver
#guard (run standard reference (days 3 high ++ days 3 maintenance)).any fun t =>
  (run standard reference (days 3 high)).any fun first =>
    (run standard first.state (days 3 maintenance)).any fun last =>
      t.state == last.state && t.state.total == reference.total + 1800 &&
      t.carbOx == first.carbOx + last.carbOx && t.carbOx + t.fatOx == 12000 &&
      t.state.vldl == reference.vldl + t.exported - t.cleared
#guard (run standard reference (days 14 high)).any fun t =>
  (run {standard with adaptation := 0} reference (days 14 high)).any fun fixed =>
    t.carbOx > fixed.carbOx && t.fatOx < fixed.fatOx && t.dnl < fixed.dnl &&
    t.state.total == fixed.state.total
end DynamicsTests

namespace ValidationTests
open NutriForm.Validation
open NutriForm.Insulin

-- Recorded before scoring the primary test arms. No test outcome enters fitGrid.
def expectedPredictions : List Rat :=
  [99161/625000, 2897/160000, 1129091/5000000, 450763/10000000]

#guard candidates.length == 98
#guard (winner []).isNone
#guard (trainOn [] 0).isNone
#guard heldOut.any fun rs => rs.map (fun x => x.changePP) == [56/100,4/100,154/100,-9/100]
#guard (validate 0).any fun r =>
  let p := r.chosen.params
  let fitted := losses Prediction.fitted r.test
  let previous := losses Prediction.original r.test
  r.fits.length == 98 && r.train.length == 3 && r.test.map Prediction.fitted == expectedPredictions &&
  p.satDelivery == 1/10 && p.unsatDelivery == 0 && p.clearance == 1/2 &&
  (ties r).length == 2 && (ties r).all (fun t => equivalent r t 0) &&
  fitted.count == 4 && fitted.absolute < previous.absolute && fitted.squared > previous.squared

#guard (Beverage.fitLine []).isNone
#guard (Beverage.fitLine [⟨1,2⟩,⟨1,3⟩]).isNone
#guard Beverage.hypotheses.all fun h =>
  Beverage.predict Beverage.solution h .hfcs55 25 == -448/1095

def walk : Context.Session := ⟨.walk,30,70,17/2,1/2⟩
example : walk.cost = 63 := by decide +kernel
#guard (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance walk 2).any
  fun s => s.total == Dynamics.reference.total - 126
#guard (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance
  {walk with minutes := 0} 2) == some Dynamics.reference
#guard (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance
  {walk with minutes := 361} 1).isNone
#guard (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance
  {walk with sleepHours := 3} 1).isNone
#guard (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance
  {walk with minutes := 0, sleepHours := 4} 1).any fun s =>
    s.total == Dynamics.reference.total && s.insulin != Dynamics.reference.insulin
#guard Drinks.all.all fun d =>
  Drinks.simulate Dynamics.standard .replace d 50 0 14 == some Dynamics.reference &&
  (Drinks.simulate Dynamics.standard .add d 50 (1/20) 14).any fun s =>
    s.total == Dynamics.reference.total + 2800
#guard (Drinks.simulate Dynamics.standard .replace .orange 251 0 14).isNone
#guard (Drinks.simulate Dynamics.standard .add .fructose 50 (101/100) 14).isNone
#guard (Drinks.simulate Dynamics.standard .add .fructose 50 0 1) !=
  (Drinks.simulate Dynamics.standard .add .fructose 50 (1/20) 1)
end ValidationTests

namespace AdditionalValidationTests
open NutriForm.Validation
open NutriForm.Insulin

#guard (validate (-1)).isNone && (validate 2).isNone
#guard heldOut.any fun rs => [Trial.luukkonen, .lipogain, .lipogain2].all fun trial =>
  let allRows := training ++ rs
  let excluded := onlyStudy trial allRows
  let train := excluding trial allRows
  excluded.length + train.length == 7 && !excluded.isEmpty &&
    train.all (fun x => x.protocol.trial != trial)
#guard (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance
  ⟨.walk, 30, 70, 17/2, 0⟩ 1).any fun first =>
  (Context.simulate Dynamics.standard Dynamics.reference Dynamics.maintenance
    ⟨.walk, 30, 70, 17/2, 1⟩ 1).any fun second =>
    first.total == second.total && first.glycogen != second.glycogen
#guard (Drinks.simulate Dynamics.standard .replace .orange 50 (1/20) 14).any fun t =>
  t.total == Dynamics.reference.total && t.lipid.liver > Dynamics.reference.lipid.liver
end AdditionalValidationTests

namespace IntegratedTests
open NutriForm.Insulin NutriForm.Insulin.Integration NutriForm.Validation.Sugar

#guard products.length == 14 && (products.map Product.id).eraseDups.length == 14
#guard products.all fun p => Id.run do
  let a := Matrix.absorb p.processing 25
  return a.bins.sum + a.residual == 25 && (p.food {}).fastFraction == a.bins.sum / 25

#guard (Integration.run full (protocol orange 50 3 2 3)).any fun s =>
  s.body.total == initial.body.total + 400 && s.memory.surplus > 0
#guard (Integration.run original (protocol hfcs 50 4 14 0)).any fun s =>
  (Drinks.simulate Dynamics.standard .add .hfcs55 50 0 14).any fun old =>
    old == s.body.tissue && s.body.total == old.total
#guard (Integration.run full (protocol glucose 251 3 0 1)).isNone
#guard (Integration.run full (protocol orange 20 2 1 0)).isNone
#guard (Integration.run {full with retention := 2} (protocol orange 20 3 1 0)).isNone
#guard (Integration.run full (protocol fructose 50 4 1 0)).any fun s =>
  s.body.total == initial.body.total + 200 && s.body.lactate > 0 &&
    s.body.gutFructose > 0 && s.body.delayedCarbon > 0
#guard (Integration.run full (protocol orange 50 3 1 0 ++ protocol orange 0 3 1 0)).any fun s =>
  s.body.total == initial.body.total + 200 && s.body.lactate == 0 &&
    s.body.gutFructose == 0 && s.body.delayedCarbon == 0
#guard (Integration.run full (List.replicate 3
  ({food := orange.food {}, grams := 50, session := ⟨.walk,30,70,6,1/2⟩} : Integration.Day))).any
  fun s => s.body.total == initial.body.total + 3*(200-63) && s.memory.sleepDebt > 0 &&
    s.memory.fitness > 0
#guard profile.get.any fun xs => best.get.any fun fit =>
  fit.model.retention == 7/100 && xs.length == 21 && xs.all (fun x => decide (fit.error ≤ x.error))
#guard forecasts.get.any fun fs => Id.run do
  let some [legacy,matched,tracer,matrix,adaptation,fitted] := fs.mapM score | return false
  return fitted.fructoseAE < legacy.fructoseAE && fitted.hfcsMAE < legacy.hfcsMAE &&
    fitted.glucoseAE > legacy.glucoseAE && fitted.liverMAE < matched.liverMAE &&
    adaptation.liverMAE > matrix.liverMAE && tracer.liverMAE < legacy.liverMAE &&
    fitted.matsudaMAE > (27/100 : Rat) && fitted.matsudaMAE < (30/100 : Rat)
#guard NutriForm.Validation.Flavanone.byConcentration 10 0 == none
#guard (NutriForm.Validation.Flavanone.byConcentration 0 300) == some 0
end IntegratedTests

namespace MechanismChecks
open NutriForm.Insulin
open NutriForm.Insulin.Integration

example : Fructose.route 0 = some ⟨0,0,0,0,0,0,0⟩ := by decide +kernel
example : Fructose.route (-1) = none := by decide +kernel
example : (Fructose.route 30).map Fructose.Fate.total = some 30 := by decide +kernel
example : (Fructose.route 30).map Fructose.Fate.firstPass = some (2565/100) := by decide +kernel
example : (Fructose.route 30).map Fructose.Fate.systemicFructose = some (435/100) := by decide +kernel

#guard products.all fun p => [Drinks.Mode.add,.replace].all fun mode =>
  let x : Integration.Day := {food := p.food {}, grams := 50, mode := mode, session := ⟨.cycle,30,70,6,1/2⟩}
  (Integration.run full (List.replicate 3 x)).any fun s =>
    s.body.total == initial.body.total + 3*x.net && decide s.memory.valid
#guard [fructose,glucose,orange,hfcs,sucrose].all fun p =>
  [Drinks.Mode.add,.replace].all fun mode =>
    let x : Integration.Day := {food := p.food {}, grams := 50, mode, servings := 4}
    (Integration.run original (List.replicate 5 x)).any fun s =>
      Drinks.simulate Dynamics.standard mode p.drink 50 0 5 == some s.body.tissue
#guard Adaptation.Evidence.heldOut.length == 8
#guard Adaptation.Evidence.meanError Adaptation.Evidence.heldOut Adaptation.Evidence.Result.error <
  Adaptation.Evidence.meanError Adaptation.Evidence.heldOut Adaptation.Evidence.Result.oldError
#guard (Adaptation.runSchedule Dynamics.standard ⟨Dynamics.reference, {}⟩
    Adaptation.demoSchedule).any fun xs =>
      xs.length == 5 && (xs[4]?.any fun x => x.memory.sleepDebt == 444/100)
#guard (NutriForm.Validation.Flavanone.mae (fun _ => some 0)) == some (505/100)
#guard (NutriForm.Validation.Flavanone.mae (fun x =>
    NutriForm.Validation.Flavanone.byConcentration x.mg x.ml)).any fun e =>
    e > 425/100 && e < 427/100

end MechanismChecks

namespace CompositionTests
open NutriForm.Food
def sample : Profile := {
  id := "us-test"
  title := "Exact test record"
  category := "9"
  basis := 100
  facts := [⟨"c","vitamin",.mg,"C",.value 50,""⟩,
            ⟨"fiber","fiber",.g,"Fiber",.value 2,""⟩,
            ⟨"water","base",.g,"Water",.value 80,""⟩,
            ⟨"sugars","base",.g,"Sugars",.value 10,""⟩,
            ⟨"glucose","base",.g,"Glucose",.value 2,""⟩,
            ⟨"sucrose","base",.g,"Sucrose",.value 5,""⟩,
            ⟨"fructose","base",.g,"Fructose",.value 3,""⟩] }
def rule : Process := ⟨"270","9","Citrus", [("c",95/100)]⟩
#guard sample.read "c" .g == .missing
#guard (sample.portion 250).any fun p => p.read "c" .mg == .value 125
#guard (sample.portion 0).isNone
#guard (sample.atSugars 25).any fun p => p.basis == 250 && p.read "sugars" .g == .value 25
#guard (sample.process rule 85).any fun p => p.read "c" .mg == .value (95/2) &&
  p.read "fiber" .g == .missing
#guard (sample.process {rule with group := "11"} 80).isNone
#guard (sample.water (-81)).isNone
#guard (sample.water 100).any fun p => p.basis == 200 && p.read "c" .mg == .value 50
#guard (sample.removeFiber 3).isNone
#guard (sample.removeFiber 1).any fun p => p.basis == 99 && p.read "fiber" .g == .estimate 1
#guard quantity "0!Z" == some (.estimate 0,"Z")
#guard quantity "T" == some (.trace,"")
#guard quantity "ND" == some (.undetected,"")
#guard quantity "<40" == some (.below 40,"")
#guard quantity "" == some (.missing,"")
#guard quantity "-1" == none
#guard (Quantity.below 40).scale (1/2) == .below 20
#guard sugarDose sample == some (10,11/20)
#guard uptake sample 1 [⟨"fiber",.g,1/10,none⟩,⟨"c",.mg,1/100,none⟩] == some (3/10)
#guard uptake sample 1 [⟨"b7",.mcg,1,none⟩] == none
#guard uptake sample 1 [⟨"c",.mg,1,none⟩] == some 0
#guard (curve sample .juice 25 []).any (fun a => a == NutriForm.Insulin.Matrix.absorb NutriForm.Insulin.Matrix.glucoseDrink 25)
#guard (curve sample .juice 25 [⟨"c",.mg,1/100,none⟩]).any fun a =>
  a.bins.sum + a.residual == 25 && a.remaining.intestine > 0
example : vitaminCFraction 500 = 73/100 := by decide +kernel
example : (colonic 15) = ⟨137,11,20⟩ := by decide +kernel
example : hesperetinPeak 222 = 46/100 := by decide +kernel
example : retinolActivity 10 12 24 24 = 13 := by decide +kernel
example : folateEquivalent 50 60 = 150 := by decide +kernel
example : available 5 (11/10) = none := by decide +kernel
example : Challenge.prediction 100 100 = Challenge.prediction 200 200 := by decide +kernel
#guard uptake sample 1 [⟨"c",.mg,1/1000,some ("fiber",.g)⟩] == some (9/10)
#guard uptake sample 1 [⟨"c",.mg,1/1000,some ("missing",.g)⟩] == none
#guard (CLI.Food.termsFor sample ["fiber*c=0.1","c*fiber=0.1"]).isNone
end CompositionTests

namespace InteractionTests
open Validation.Interactions Validation.RecipeAudit
#guard (leastSquares [] []).isNone
#guard (leastSquares [[1],[1,2]] [3,4]).isNone
#guard (leastSquares [[1],[1]] [3]).isNone
#guard (leastSquares [[1,1],[2,2]] [5,10]).isNone
#guard leastSquares [[1,0],[1,1],[1,2]] [1,3,5] == some [1,2]
#guard train.length == 7
#guard (fit .product train).any fun b =>
  CLI.IR.Pathways.precise b.mae == "0.3122" && CLI.IR.Pathways.precise (b.contrast true) == "0.0076"
#guard (sensitivity .product (·.contrast)).map CLI.IR.Pathways.precise == some "0.0487"
#guard roundingWins == some (128,128)
#guard Validation.OrangeInteraction.readingChecks.any fun xs =>
  xs.length == 9 && (xs.filter fun (a,b) => b < a).length == 3
#guard CLI.IR.InteractionReport.exportRows.any fun rs =>
  rs.length == 62 && (rs.map fun r => (r.suite,r.study,r.endpoint,r.arm,r.model)).eraseDups.length == 62
#guard !(pairs [CompositionTests.sample]).any (·.jointFit)
#guard (pairs [CompositionTests.sample]).any fun p => p.matches "fiber" "c" && p.complete == 1
end InteractionTests

namespace MechanismTests
open Validation Validation.Calibration Validation.Uncertainty Insulin.Integration

#guard (Interactions.weightedLS [[1],[1]] [1,5] [3,1]) == some [2]
#guard (Interactions.weightedLS [[1],[1]] [1,5] [0,1]).isNone
#guard (Interactions.weightedLS [[1],[1]] [1,5] [1]).isNone
#guard (tune .separate (1/2)).any fun s => s.shape == .separate (2/5)
#guard (tune .shared (1/2)).any fun s => s.shape == .shared (1/10)
#guard (fitDavis ⟨.separate 0,true,1/2⟩).isNone
#guard (fitDavis ⟨.product,true,2⟩).isNone
#guard (contrast ⟨.product,true,1/2⟩ germanJuice germanJuice) == some ⟨0,0⟩
#guard (evaluate ⟨.separate (2/5),false,1/2⟩ german >>= Uncertainty.mae).map
  CLI.IR.Pathways.precise == some "0.4733"
#guard (FirstHour.rows (1/2)).any fun xs => xs.length == 10 && xs.all (0 ≤ ·.2.fitted.variance)
#guard (FirstHour.rows 2).isNone
#guard (Jackknife.refit HFCSInteraction.le GlucoseSamples.leanCohort) ==
  some (DoseResponse.predict HFCSInteraction.le.glucoseGrams HFCSInteraction.le.fructoseGrams)
#guard (Jackknife.run HFCSInteraction.le).any fun r =>
  72 < r.lower && r.lower < r.upper && r.upper < 83 && 0 < r.variance
#guard (KineticTransfer.prepare {} hfcs 50 0).isNone
#guard (KineticTransfer.prepare {} hfcs (-1)).isNone
#guard (KineticTransfer.prepare {} hfcs 125).any fun x =>
  x.unabsorbed > 0 && x.net == 500-4*x.unabsorbed &&
  let y := {x with mode := .replace}
  y.background.carb == 125 && (day full initial y).any fun s =>
    s.body.total + 4*y.unabsorbed == initial.body.total
#guard (day full initial {food := hfcs.food {},grams := 10,unabsorbed := 11}).isNone
#guard (KineticTransfer.prepare ⟨false,none⟩ orange 50).any fun d =>
  d == ({food := orange.food {},grams := 50} : Insulin.Integration.Day)
#guard (Factorial.scores Factorial.training.glucoseAUC Factorial.holdout.glucoseAUC).map
  CLI.IR.fmt == ["3.69","2.88","3.00"]
end MechanismTests

namespace MealTests
open Insulin Insulin.Integration Insulin.MealSchedule Validation.Meals

#guard (slope []).isNone
#guard (mae []).isNone
#guard (prepare (ofProduct orange 100 12 0)).isNone
#guard (prepare (ofProduct orange 125 0 3)).isNone
#guard (prepare (ofProduct orange 100 4 (1/2))).any fun d =>
  d.background.carb == 200 && d.displaced == 50 && d.net == 200
#guard (prepare (ofProduct orange 100 0 (-1/10))).any fun d => d.net == 440
#guard (MealSchedule.protocol (ofProduct hfcs 50 0 (1/2)) 1 1).any fun ds =>
  ds.length == 2 && ds[1]?.any fun d => d.mode == .replace && d.compensation == 0
#guard (day full initial {food := orange.food {},grams := 50,mode := .replace,compensation := 1/5}).isNone
#guard (window Matrix.pilotOrangeJuice 12).bins.sum > (window Matrix.pilotOrangeJuice 8).bins.sum
#guard (window Matrix.pomaceOrangeJuice 4).bins == (FiberKinetics.absorb {} Matrix.pomaceOrangeJuice 1).bins
#guard (Pairing.comparisons true).any fun rs => rs.map (·.observed) == [-1575/2,-1125/2,-450,-1515/2]
#guard Order.comparisons.length == 6
#guard (Compensation.buffet 0).all fun r => r.baseline == r.predicted
#guard (Compensation.lunch 1).all fun r => r.predicted == 0
#guard Individual.leaveOneOut.any fun rs => rs.length == 12
#guard (Individual.comparisons.bind mae).any fun (a,b) => a < b
#guard (Validation.MealTransfer.timingGap []).isNone
end MealTests

namespace RegulationTests
open Insulin.Exposure Insulin.Regulation Validation

#guard (analyze [] 90).isNone
#guard (analyze [⟨0,90⟩] 90).isNone
#guard (analyze [⟨0,90⟩,⟨0,150⟩] 90).isNone
#guard (analyze [⟨0,90⟩,⟨30,100⟩,⟨25,120⟩] 90).isNone
#guard (analyze [⟨0,90⟩,⟨20,-1⟩] 90).isNone
#guard (analyze [⟨0,100⟩,⟨30,120⟩,⟨60,80⟩] 100).any fun r =>
  r.positive == 450 && r.net == 300 && r.minutesAbove == 45 && r.peakMinute == 30
#guard (analyze broad 120).any fun r => r.minutesAbove == 0
#guard (analyze brief 120).any fun r => r.minutesAbove == 30
#guard Excursions.rows.any fun rs => rs.length == 68 && (rs.filter (·.glpNet.isSome)).length == 64
#guard (Excursions.series [1,2,3]).isNone
#guard (Excursions.rows.bind fun rs => Excursions.score .incretin rs).isNone
#guard Excursions.personDifferences.any fun xs => xs.length == 12 && (xs.filter (· > 0)).length == 6
#guard (Feedback.tests .energy).any fun rs => rs.length == 6
#guard (Feedback.tests .energy false).any fun rs => rs.getLast?.any fun r => r.predicted == 891
#guard sensitivity {} .dinner == 746/1000
#guard sensitivity ⟨true,true⟩ .breakfast == 835/1000
#guard responsivity ⟨false,false⟩ .dinner == 1
#guard (day Insulin.Integration.full ⟨Insulin.Integration.hfcs,120,60,.energy,{}⟩ {}).any fun t =>
  t.displaced.length == 3 && t.state.body.total == Insulin.Integration.initial.body.total + t.net
#guard (day Insulin.Integration.full ⟨Insulin.Integration.orange,120,360,.energy,{}⟩ {}).isNone
end RegulationTests

namespace LongitudinalTests
open Validation Validation.Longitudinal Validation.FollowupData

#guard (cohort .resistance transplant).any fun rs =>
  rs.length == 190 && mean (rs.map (·.prior)) == 1
#guard (cohort .resistance walking).any fun rs =>
  rs.length == 15 && mean (rs.map (·.prior)) == 1
#guard (cohort .resistance transplant true).isNone
#guard (cohort .resistance []).isNone
#guard (cohort .diabetesRange walking).any fun rs => rs.all (·.outcome == 0)
#guard (cohort .diabetesRange transplant).any fun rs => (rs.map (·.outcome)).sum == 4

-- Evaluate the analytical leave-one-out residual against an actual refit.
def deletionCheck (endpoint : Endpoint) : Option Bool := do
  let rs ← cohort endpoint transplant
  let first :: rest := rs | none
  let b ← fit endpoint false true rs
  let c ← fit endpoint false true rest
  return (← b.diagnostic first).1 == c.predict first - first.outcome

#guard deletionCheck .resistance == some true
#guard deletionCheck .diabetesRange == some true
#guard (Longitudinal.compare .resistance).any fun r =>
  r.external.2 < r.external.1 && r.internal.2 > r.internal.1 &&
  r.minGain < 0 && r.maxGain > 0 && r.slope.abs < r.hc3 && r.wins == 9
#guard (Longitudinal.compare .resistance false true).any fun r => r.external.2 > r.external.1
#guard CardioLong.aucAdjustedPeakEffect.isNone
end LongitudinalTests

namespace DietTests
open Validation.Benchmark

def testRow (id label : String) (y : Rat) : Row := ⟨id,label,y,0,1,0,2⟩
def mixed : Suite := ⟨"mixed","endpoint","unit","constant","test",[testRow "A" "1" 1],
  [testRow "B" "1" 1,testRow "B" "2" 1,testRow "C" "1" 5],"test"⟩
#guard mixed.valid
#guard (assess mixed).any fun (_,s) => s.model == 2 && s.baseline == 3 && s.nStudies == 2 &&
  s.lower == 3/2 && s.upper == 3 && s.wins == 2
#guard (assess {mixed with test := [testRow "A" "2" 1]}).isNone
#guard (assess {mixed with train := []}).isNone
#guard (assess {mixed with test := [testRow "B" "1" 2,testRow "B" "1" 4]}).isNone
#guard (assess {mixed with train := [testRow " " "arm" 0]}).isNone
#guard (score [{testRow "B" "1" 1 with high := 0}]).isNone
#guard (Validation.Registry.suites ()).any fun ss =>
  ss.length == 24 && ss.all fun s => (assess s).any fun (_,t) => t.lower ≤ t.model && t.model ≤ t.upper
#guard (score Validation.Ketones.suite.test).any fun s => s.model < s.baseline
#guard (score Validation.Registry.twoLevel.test).any fun s => s.model > s.baseline
#guard (score Validation.Cholesterol.suite.test).any fun s =>
  s.model < s.baseline && s.baseline < s.upper && s.wins == 3 && s.nStudies == 3
#guard (score Validation.Adipose.longitudinal.test).any (·.nStudies == 2)

open Insulin.WholeDiet
def diet : Diet := ⟨⟨100,100,175⟩,30,40,20⟩
def options : Scenario := ⟨1800,⟨1/8,some 72000,1/2⟩,3/4,1/5,1/4,1/2⟩
#guard (step options {} diet).any fun f =>
  f.state.total == ({} : State).total + 50 && f.state.fat.other ≤ 72000 &&
    0 < f.routed.pools.glucoseKcal && 0 < f.routed.ketoneOxidationKcal &&
    f.state.nitrogen.total == 4 && f.state.nitrogen.gut == 1
#guard (step {options with fatToKetones := 2} {} diet).isNone
#guard (step options {} {diet with saturated := 95}).isNone
#guard (step {options with demandDaily := 5} {} diet).isNone
#guard (Insulin.Adipose.clampReleaseRatio 0).isNone
#guard (Food.Plans.parseRecipe "sample us174033=180 us169704=100").isSome
#guard (Food.Plans.parseRecipe "missing").isNone
#guard (Food.Plans.parseRecipe "invalid us174033=-1").isNone
end DietTests

namespace FoldTests
open Validation Validation.StudyFolds

#guard (rotate ([] : List (Trial Rat)) fitNitrogen).isNone
#guard (rotate [⟨"a","1",1,0⟩,⟨"a","2",2,3⟩] fitNitrogen).isNone
#guard (results ()).any fun rs => rs.length == 2 && rs.all fun (label,_,rows) =>
  (Benchmark.score rows).any fun s =>
    if label == "LDL-C" then s.nStudies == 4 && s.model < s.baseline && s.wins == 3
    else s.nStudies == 3 && s.model > s.baseline

-- A fit on the two DIVAS observations must reproduce the fixed model
-- even for references other than DIVAS.
#guard (do
  let rule ← fitLipids (lipidData.filter (·.study == "DIVAS"))
  let comparisons ← lipidData.mapM fun t => do
    let m ← Insulin.Cholesterol.forecast 100 t.inputs.reference t.inputs.candidate
    return (← rule t.inputs).central == m.change
  return comparisons.all id) == some true

-- Changing an excluded outcome may change its loss, never the paired forecasts.
#guard (do
  let predict := fun rs => (fold rs "DIVAS" fitLipids).map fun ys =>
    ys.map fun r => (r.baseline,r.predicted,r.low,r.high)
  let a ← predict lipidData
  let b ← predict (lipidData.map fun t =>
    if t.study == "DIVAS" then {t with outcome := 99} else t)
  return a == b) == some true
end FoldTests

namespace CholesterolAudit
open Insulin.Cholesterol
#guard Calibration.mufaLdlRatio == 985/1098
#guard Calibration.pufaLdlRatio == 962/1098
#guard (forecast 3 ⟨17,11,4⟩ ⟨18,11,4⟩).isNone
#guard (forecast 3 ⟨17,11,4⟩ ⟨17,11,4⟩).any fun r => r.change == 0
#guard (forecast 3 Validation.Cholesterol.butter Validation.Cholesterol.cheese).isNone
#guard (do
  let a := Calibration.reference
  let b := Calibration.mufa
  let c := Calibration.pufa
  let ab ← forecast 3 a b
  let bc ← forecast ab.ldlC b c
  let ac ← forecast 3 a c
  return bc.ldlC == ac.ldlC) == some true
#guard (Validation.StudyFolds.lipidRotation false).any fun s =>
  s.nStudies == 3 && s.model > s.baseline
#guard (Validation.StudyFolds.lipidRotation true).any fun s =>
  s.nStudies == 4 && s.model < s.baseline
#guard Food.Sunflower.refined.sterols 25 == 5528/100
#guard Food.Sunflower.crude.tocopherols 25 > Food.Sunflower.refined.tocopherols 25
end CholesterolAudit

namespace VascularTests
open Insulin.ApoB
#guard (integrate []).isNone
#guard (integrate [⟨1,40⟩]).isNone
#guard (integrate [⟨1,40⟩,⟨1,45⟩]).isNone
#guard (integrate [⟨1,40⟩,⟨0,45⟩]).isNone
#guard (integrate [⟨1,40⟩,⟨2,-1⟩]).isNone
#guard (integrate [⟨20,100⟩,⟨25,80⟩,⟨40,60⟩]).any fun h =>
  h.area == 1500 && h.average == 75 && h.widestGap == 15 && h.lower == 1300 && h.upper == 1700
#guard (gapArea 15 1 2).isNone
#guard (Validation.ApoB.fit none []).isNone
#guard (Validation.ApoB.trialSuite.bind Validation.Benchmark.assess).any fun (_,s) =>
  s.nStudies == 3 && s.model > s.baseline && s.wins == 1
#guard Validation.ApoB.rotation.any fun s => s.nStudies == 7 && s.model > s.baseline
#guard (Validation.Benchmark.assess Validation.Plaque.suite).any fun (_,s) =>
  s.model > s.baseline && s.nStudies == 2
#guard Validation.Registry.vascular.any fun suites =>
  suites.length == 8 && (suites.map fun s => s.train.length+s.test.length).sum == 75
#guard (Validation.DairyBalance.forecast 1200 80 (39/10)).any fun b =>
  b.fecal == 8475/1000 && b.fecal + b.apparentAbsorbed == 80
#guard (Validation.DairyBalance.forecast 1600 4 1).isNone
#guard (Insulin.DairyMatrix.forecast 40).any (fun f => f.center == -43/210)
#guard (Food.Oxidation.forecast 5 15 [⟨4,185,1⟩]) == some 5
#guard (Food.Oxidation.forecast 5 15 [⟨4,185,11/10⟩]).isNone
#guard (Food.Oxidation.forecast 5 15 [⟨4,100,0⟩]).isNone
end VascularTests

namespace VascularRiskTests
open Validation.VascularRisk

def person : Person := ⟨2007,59,1,2,1,60,0,100,120,0,5,25,0,none,none⟩
#guard (Followup.mk person 59 0).label 60 false == none
#guard (Followup.mk person 60 0).label 60 false == some false
#guard (Followup.mk person 60 1).label 60 false == some true
#guard (Followup.mk person 61 1).label 60 false == some false
#guard (Followup.mk person 50 5).label 60 false == some false
#guard (Followup.mk person 50 5).label 60 true == some true
#guard (features .resistance person).isNone && (features .inflammation person).isNone
#guard (fit #[⟨#[1],0,1⟩]).isNone
#guard (fit #[⟨#[1],1,1⟩,⟨#[1],0,3⟩]).any fun b =>
  (probability b #[1] - 0.25).abs < 0.000001
#guard auc #[⟨0.3,true,1⟩,⟨0.3,false,3⟩,⟨0.1,false,1⟩] == some 0.625
#guard (auc #[⟨0.3,true,1⟩]).isNone
#guard pairedSE #[⟨person,true⟩,⟨{person with psu := 2},false⟩] #[1,0] == some 0.5
#guard (matched #[⟨person,true⟩,⟨{person with apo := 105},false⟩]
  #[⟨0.8,true,1⟩,⟨0.2,false,1⟩] 5).concordance == some 1
#guard (matched #[⟨person,true⟩,⟨{person with apo := 105},false⟩]
  #[⟨0.8,true,1⟩,⟨0.2,false,1⟩] 0).concordance.isNone
#guard (Validation.PressureTrials.predict [] 12).isNone
#guard (Validation.PressureTrials.predict [Validation.PressureTrials.sprint] 14.8).any
  fun p => (p-0.75).abs < 0.000001

end VascularRiskTests

namespace SerialPlaqueTests
open Validation.SerialPlaque

#guard (allArms ++ optimal).all Arm.valid
#guard (studies earlier).all fun s => !(studies excluded).contains s
#guard (studies (eligible allArms .pav)).length == 11
#guard (studies (eligible allArms .cap)).length == 4
#guard (studies (eligible allArms .arc)).length == 3
#guard (studies (eligible allArms .nirs)).length == 2
#guard (solve #[#[1,2,3],#[2,5,8]]) == some #[(-1 : Rat),2]
#guard (solve #[#[1,1,1],#[1,1,1]]).isNone
#guard (fit .pav .serial []).isNone
#guard (fit .pav .serial (eligible earlier .pav) 0).isNone
#guard (contrast "PACMAN-AMI").any fun t =>
  t.deltaPAV == -121/100 && t.deltaB == -421/10 && t.deltaLDL == -547/10
#guard (contrast "OPTIMAL").isNone
#guard (gapScores .serial false).any fun rs => rs.map (·.study) == studies excluded
#guard (splitScore .cap .image (eligible earlier .cap) (eligible earlier .cap)).isNone
#guard (splitScore .nirs .serial (eligible earlier .nirs) (eligible excluded .nirs)).any
  fun rows => rows.length == 2 && rows.all (·.predicted == -164/10)
#guard (splitScore .pav .serial (eligible earlier .pav) (eligible excluded .pav)).any
  fun rows => rows.length == 4 && mae rows > 64/100 && mae rows < 641/1000
#guard (studyErrors [⟨"A","a",0,2⟩,⟨"A","b",0,4⟩,⟨"B","c",1,2⟩]) == [3,1]

end SerialPlaqueTests

namespace ArteryTests
open Insulin.Artery Validation.Artery

#guard (run {} {} [(-1,⟨1,1,0,1⟩)]).isNone
#guard (run {} {} [(1,⟨1,1,0,-1⟩)]).isNone
#guard (run {} {cap := -1} []).isNone
#guard (run {healing := -1} {} []).isNone
#guard (run {} {} [(1,⟨1,1,0,1⟩)]).any fun s =>
  s.valid && s.cap == 1 && s.retained == 1 && s.lipid == 1 &&
  s.immune == 1 && s.mineral > 0 && s.breach > 0 && s.clot > 0
#guard (run {disruption := 0} {} [(1,⟨1,1,0,1⟩)]).any fun s =>
  s.breach == 0 && s.clot == 0
#guard (run {disruption := 0} {} [(1,⟨1,1,1,1⟩)]).any fun s =>
  s.breach == 0 && s.clot > 0
#guard (run {} {} [(1,⟨2,2,0,0⟩)]).any fun s =>
  s.retained > 1 && s.lipid > 1 && s.immune > 1 && s.cap < 1 && s.clot == 0
#guard (run {disruption := 0, coagulation := 0} {breach := 1, clot := 1}
  [(1,⟨1,1,0,1⟩)]).any fun s => s.breach < 1 && s.clot < 1
#guard (fitCT #[⟨0,2⟩]).isNone
#guard (fitCT #[⟨4,9⟩,⟨9,16⟩]).any fun f =>
  f.mineralVelocity == 1 && deposit 9 f.mineralVelocity 2 == 25
#guard (concordance #[⟨0,0,1,1⟩,⟨0,0,1,0⟩,⟨0,0,2,0⟩] #[1,1,1]) == some (0.5,1)
#guard (concordance #[⟨0,0,3,0⟩,⟨0,0,1,1⟩,⟨0,0,2,1⟩] #[1,2,3] 1) == some (1,2)
#guard (armError .pav Validation.SerialPlaque.earlier Validation.SerialPlaque.earlier (some {})).isNone
end ArteryTests

namespace KineticsTests
open Validation

#guard (CalciumKinetics.profile #[]).isNone
#guard (CalciumKinetics.fitPower #[⟨1,2⟩] 1.5).isNone
#guard (CalciumKinetics.fitPower #[⟨4,9⟩,⟨9,16⟩] 0.5).any fun g =>
  (g.rate-2).abs < 0.000001 && g.loss < 0.000001
#guard CalciumKinetics.forecast 1 1 2 0 == 0
#guard (TracerKinetics.recovery 1 0 1) == some (1,1,1)
#guard (TracerKinetics.lossRate 1 2 1).isNone
#guard (TracerKinetics.compatibleSource 1 0.5 1 1).any fun u =>
  (Float.exp (-1) + u*(1-Float.exp (-1))-0.5).abs < 0.000001
#guard (LesionTransitions.identify 0.8 0.3 1).isNone
#guard (LesionTransitions.identify 0.2 0.4 0.5).any fun r =>
  (LesionTransitions.probability r false 0.5-0.2).abs < 0.000001 &&
  (LesionTransitions.probability r true 0.5-0.6).abs < 0.000001
#guard (LesionTransitions.fit #[⟨1,false,true⟩]).isNone
#guard (TissueKinetics.development .lipid).length == 7
#guard (TissueKinetics.excluded .cap).length == 12
#guard (TissueKinetics.ids (TissueKinetics.development .cap)).all fun study =>
  !(TissueKinetics.ids (TissueKinetics.excluded .cap)).contains study
#guard (TissueKinetics.validate "overlap" .cap (TissueKinetics.development .cap)
  (TissueKinetics.development .cap)).isNone
#guard (TissueKinetics.signal .cap 1 ⟨100,1,[(1,⟨1,1,0,1⟩)]⟩).any (·.abs < 0.000001)

end KineticsTests

namespace PredictionChecks
open Validation.Prediction
open Validation.CalciumUncertainty

#guard rank90 8 == 9 && rank90 9 == 9 && rank90 37 == 35 && rank90 82 == 75
#guard (cutoff90 (Array.replicate 8 1.0)).isNone
#guard cutoff90 #[1,9,2,4,3,7,5,8,6] == some 9
#guard (cutoff90 (Array.replicate 10 (-1.0))).isNone
#guard (Band.mk 2 6).score90 1 == 24
#guard (Band.mk 2 6).score90 7 == 24
#guard (Band.mk 2 6).score90 3 == 4
#guard ((Band.mk 2 6).expand 3).lower == 0
#guard (evaluate90 #[⟨1,2⟩,⟨1,2⟩,⟨1,2⟩,⟨1,2⟩] #[1,2,0,3]).any fun s =>
  s.coverage == 0.5 && s.below == 1 && s.above == 1 && s.intervalScore == 11
#guard (evaluate90 #[⟨2,1⟩] #[1]).isNone
#guard (partition 113 624).any fun (train,cal) =>
  train.size == 76 && cal.size == 37 && (train ++ cal).toList.eraseDups.length == 113 &&
    (train ++ cal).all (· < 113)
#guard (splitRows .gong .gong "volume" "all" #[] #[] 624).isNone
#guard (Validation.TurnoverUncertainty.scenarios 0.25 1).any fun v =>
  v.length == 5 && v.all (fun r => (r-0.25).abs < 0.000001)
#guard (Validation.TurnoverUncertainty.remaining 1 1 0.5).isNone
#guard (evaluate90 #[⟨1,2⟩] #[1/0]).isNone
#guard (evaluate90 #[⟨0,1e308⟩,⟨0,1e308⟩] #[0,0]).isNone
#guard (evaluate90 #[⟨1,2⟩] #[1,2]).isNone
#guard !(decide (completeSplit 3 #[0,1] #[1]))
#guard !(decide (completeSplit 3 #[0,1] #[3]))
#guard (cutoff90 (Array.replicate 9 2.0)) == some 2
#guard !(decide (near 0 (1/1000000)))
end PredictionChecks

-- Each subject deletion must remove their pairs as either case or comparator.
#guard (Validation.EventUncertainty.jackknife
    #[⟨0,0,1,1⟩,⟨0,0,2,1⟩,⟨0,0,3,0⟩] #[4,1,2]).any fun (c,loo) =>
  (c - 2/3).abs < 0.000001 && loo == #[0,1,1]
#guard (Validation.EventUncertainty.jackknife
    #[⟨0,0,1,1⟩,⟨0,0,2,0⟩] #[4,1]).isNone
#guard (Validation.CalciumKinetics.fitPower #[⟨10,14⟩,⟨10,11⟩] 0).any (·.rate == 1)

namespace ClaimLayerTests
open ClaimEvaluation Validation.ClaimTransfer
#guard covered && splitValid && library.length == 53
#guard Evidence.topics.all fun t =>
  (query library {scope := t.openComparison, direction := .lower}).isEmpty

def statusFor (key : String) (p : Policy) (margin error : Rat := 0) : Option Status := do
  let a ← ClaimEvaluation.find? key
  return (evaluate a ⟨a.record.scope,.lower,p,margin,error⟩).status

#guard statusFor "cv-events" .clinical == some .supports
#guard statusFor "cv-events" .clinical (2/100) == some .uncertain
#guard statusFor "cv-events" .clinical 0 (2/100) == some .uncertain
#guard statusFor "cv-death" .clinical == some .uncertain
#guard statusFor "meat-total" .report == some .supports
#guard statusFor "meat-total" .randomized == some .designGap
#guard statusFor "twins-ldl" .clinical == some .outcomeGap
#guard statusFor "twins-ldl" .randomized (-1) == some .invalid
#guard statusFor "keto-tg" .report == some .pointOnly
#guard ((ClaimEvaluation.find? "cv-events").bind (absolute · 100)) == some ⟨2,30⟩
#guard ((ClaimEvaluation.find? "meat-total").bind (absolute · 100)).isNone
#guard (fit 0 [⟨"first","same",1⟩,⟨"second","same",2⟩]).isNone
#guard (held ⟨0,2,1,["duplicate"]⟩ [⟨"test","duplicate",3⟩]).isNone
#guard (families.map (fun f => f.excluded.length)).sum == 14
#guard (families.map (fun f => f.training.length + f.excluded.length)).sum == 27
#guard (families.find? (·.id == "keto") |>.bind (fun f => agreement f)).any
  (fun a => a.studies == 2 && a.separated == 2)
#guard (families.find? (·.id == "sugar") |>.bind (fun f => agreement f)).any
  (fun a => a.same == 1 && a.studies == 2)
#guard beverageRange.any (fun b => b.lower < 0 && b.upper > 0)

#guard Validation.ReliabilityFit.smoke
#guard Validation.Reliability.retain (1/5) 1 [1,1,1] == 112/125
#guard Validation.Reliability.retain (1/10) (-1) [-1,-1] == 81/100
#guard Validation.Reliability.retain 0 1 [-1,1] == 0
#guard Validation.Reliability.reference .nmolL == none

#guard Validation.Expanded.probability (1/5) 2 [1,1,1] == 112/125
#guard Validation.Expanded.probability (1/5) 2 [1,0,1] == 16/25
#guard Validation.Expanded.majority [1,0,-1] == 0
#guard Validation.Expanded.panel.any fun rows => rows.length == 56
#guard (Validation.ReliabilityFit.fitWithSE [1] [1] 1 0).any fun r =>
  (r.estimate - 1/3).abs < 1e-10
#guard (Validation.ReliabilityFit.fitWithSE [1] [] 1 0).isNone

#guard Validation.MechanismChecks.winProb (1/5) 2 [(true,false),(true,false),(true,false)] == 112/125
#guard Validation.MechanismChecks.winProb (1/5) 1 [(false,false)] == 0
#guard !(Validation.MechanismResult.mk "family" "A" ["A"] "unit" .difference 1 1 1).valid
#guard (Validation.MechanismResult.mk "family" "A" ["B"] "unit" .percentChange (-50) 0 0).valid
#guard !(Validation.MechanismResult.mk "family" "A" ["B"] "unit" .percentChange (-100) 0 0).valid
#guard Validation.EffectScale.percentChange.reverse (-50) == 100
#guard Validation.EffectScale.percentChange.reverse 100 == -50
#guard Validation.EffectScale.logRatio.reverse 0.5 == -0.5
-- Shrinking a forecast beats the baseline for either sign of a small outcome, so it cannot pass.
-- Matching the sign of the outcome can.
#guard
  let verdict := fun (y base ext : Float) =>
    (Validation.MechanismChecks.summary (["A","B","C"].map fun s =>
      ⟨"family",s,["T"],"log ratio",.logRatio,y,base,ext⟩)).toOption.bind fun rows =>
        rows.head?.bind (·.getLast?)
  verdict 0.1 1 0.5 == some "false" && verdict 0.5 0 0.4 == some "true"
#guard Validation.OmegaResponse.panel.any (fun rs => rs.length == 13)

#guard Validation.OmegaEvents.parent false "ULSAM 70" == some "ULSAM"
#guard Validation.OmegaEvents.parent true "VIP-F" == some "VIP"
#guard Validation.OmegaEvents.parent true "VIP" == none
#guard Validation.OmegaEvents.ledger.any (fun rows => rows.length == 40)

end ClaimLayerTests

namespace OilContextTests
open Validation.OilContext

def exampleDiet : Diet := { (default : Diet) with
  year := 2009, kcal := 2000, oil := 10, marked := 200,
  markedOil := 6, sat := 10, sodium := 2000, fiber := 20, sugar := 50, cause := 1, months := 96 }

#guard event exampleDiet false
#guard !event {exampleDiet with months := 97} false
#guard !event {exampleDiet with cause := 5} false && event {exampleDiet with cause := 5} true
#guard Term.value exampleDiet .oil == 1 && Term.value exampleDiet .marked == 1
#guard Term.value exampleDiet .inUPF == 0.6
#guard Term.value {exampleDiet with kcal := 4000} .oil == 0.5
#guard (predict #[exampleDiet] #[exampleDiet] ⟨"oil",[.oil]⟩ false).isNone
#guard (Validation.Benchmark.assess Validation.ProcessingTrials.intake).any fun (_,s) =>
  s.nStudies == 2 && s.model == 2431/10 && s.baseline == 5704/10
#guard (Validation.OilHistory.changes (·.heart)).length == 8

end OilContextTests

namespace ProcessingTests
open Food.Processing Validation

#guard pace 37 .harder == some 25
#guard pace 25 .softer == some 37
#guard (pace 0 .unchanged).isNone
#guard (density 0 1).isNone
#guard density 250 625 == some (5/2)
#guard (factorial 20 20 1 2 3 4 5 6).isNone
#guard (UPF.forecast ⟨.harder,1.5,1.5⟩ 700 0 0).any fun r =>
  r.withTexture < 700 && r.densityOnly == 700 && r.energyScenario == r.withTexture
#guard courseIntake ⟨300,100,50⟩ ProcessingMeals.byMass == some 0
#guard (courseIntake ⟨0,80,500⟩ ProcessingMeals.byMass).isNone
#guard dose .carrageenan [⟨.carrageenan,some 1000,100⟩,⟨.celluloseGum,some 3000,10⟩] == some 100
#guard (dose .carrageenan [⟨.carrageenan,none,100⟩]).isNone
#guard (dose .soyLecithin []).isNone
#guard (dose .polysorbate80 [⟨.polysorbate80,some 1000001,1⟩]).isNone
#guard mixedPolarPct 10 20 (1/4) == some (25/2)
#guard polarGrams 150 20 10 == some 3
#guard aldehydeMg 150 11 == some (165/100)
#guard (FryingTransfer.transfer 1 10 40 2).isNone
#guard (FryingTransfer.fit FryingTransfer.excluded).isNone
#guard (ProcessingGut.markerMultiplier ⟨.celluloseGum,500,14⟩ .daily).isNone
#guard ProcessingGut.extrapolate 200 60 2000 none == some 600
#guard ProcessingGut.extrapolate 200 60 2000 (some 0) == some 60
#guard (ProcessingGut.calprotectin ProcessingGut.shake ProcessingGut.shake true).isNone
#guard UPF.suites.any fun ss => ss.length == 23 && ss.all Benchmark.Suite.valid
#guard (UPF.suites.bind fun ss => ss.find? (·.name == "Meal") |>.bind Benchmark.assess).any
  fun (_,s) => s.nStudies == 4 && s.nRows == 8 && s.model < s.baseline
#guard (Benchmark.assess ProcessingMeals.preloadSuite).any fun (_,s) => s.model > s.baseline

end ProcessingTests

namespace ProcessingHealthTests
open Validation

#guard ProcessingHealth.updateInflammation.any fun ss =>
  ss.all (fun s => Benchmark.studies s.test == ["UPDATE 2025"]) &&
    (ss[2]?.bind Benchmark.assess).any (fun (_,r) => r.model < r.baseline)


#guard ProcessingHealth.suites.any fun ss => ss.length == 22 && ss.all Benchmark.Suite.valid
#guard (ProcessingHealth.project ⟨.unchanged,1.5,1.5⟩ 700 14).any fun r =>
  r.netDelta == 0 && r.mass.weightKg == 0 && r.apo == 0 && r.homa == 0 && r.crp == 0
#guard (ProcessingHealth.project ⟨.harder,1.5,1.5⟩ 700 14).any fun r =>
  r.netDelta < 0 && r.mass.fatKg < 0 && r.apo < 0
#guard (ProcessingHealth.project ⟨.unchanged,1,1⟩ 50 7 (some ⟨.solid,200,15⟩)).any fun r =>
  r.displaced == 50 && r.netDelta == 150
#guard (ProcessingHealth.project ⟨.unchanged,1,1⟩ 800 0).isNone
#guard (ProcessingHealth.project ⟨.unchanged,1,1⟩ 800 57).isNone
#guard (ProcessingHealth.project ⟨.unchanged,1,1⟩ 800 7 (some ⟨.drink,111,200⟩)).isNone
#guard (ProcessingCohort.linear #[] 10).isNone
#guard (ProcessingCohort.predict #[] #[] ProcessingCohort.core ProcessingCohort.heart true 10).isNone

end ProcessingHealthTests

namespace AdaptiveProcessingTests
open Validation

#guard (AdaptiveProcessing.project 0 250).isNone
#guard (AdaptiveProcessing.project 183 250).isNone
#guard (AdaptiveProcessing.protein 12 2000 15).any (·.adaptive.weightKg == 0)
#guard (AdaptiveProcessing.protein 12 2000 30).any (·.adaptive.weightKg < 0)
#guard (AdaptiveProcessing.protein 12 2000 2).isNone
#guard AdaptiveProcessing.suites.get.any fun ss =>
  ss.length == 34 && ss.all Benchmark.Suite.valid && (ss.map (·.test.length)).sum == 107
#guard (AdaptiveProcessing.fastingByHormone .ghrelin).test.length == 5
#guard (DietaryGlycation.portion .cel 30 1 ⟨0.3,some 1⟩ ⟨0.9,none⟩).isSome
#guard (DietaryGlycation.portion .cel 30 0.9 ⟨0.3,some 1⟩ ⟨0.9,none⟩).isNone
#guard (MitoAdaptation.couplingIndex 0 0).isNone
#guard (InflammatoryFeedback.bogalusa.map fun p =>
  InflammatoryFeedback.advance p ⟨0,0⟩) == some ⟨0,0⟩

end AdaptiveProcessingTests

namespace PanelTests
open Validation

#guard CLI.LongitudinalPanel.pooled.get.any (fun ss => ss.length == 5 && ss.all Benchmark.Suite.valid)
#guard FeedingPanel.comparisons.length == 41
#guard !CLI.FeedingPanel.complete #[]
#guard (CLI.FeedingPanel.parse "0\t1").isNone
#guard (FeedingPanel.bounds [] default).isNone
#guard (GenotypeTransfer.rows.bind Benchmark.score).any fun s =>
  s.nStudies == 8 && s.model > s.baseline
#guard TrainingResponse.transfers.all (fun r => r.train != r.test)
#guard (FluidPanel.forecast default 1.5).isNone
#guard (IntegratedAppetite.ablation .joint).any fun (_,outcome) => outcome.model > outcome.baseline
#guard (FeedingPanel.bounds (List.replicate 9 ⟨fun _ => 1,2⟩) default) == some (-1,3)
#guard (FeedingPanel.measures #[default] #[default] ⟨.weight,.diet,.staged,10,false⟩ .staged).isNone

end PanelTests

namespace PanelAssays
open Validation.FeedingPanel
#guard !eligible ⟨.resistance,.person,.fasting,10,false⟩ default
#guard !eligible ⟨.inflammation,.person,.fasting,10,false⟩ default
#guard (features .resistance .crossMarker {(default : Period) with
  early := 2000, baseHoma := some 2, baseCRP := some 1, homa := some 3}) ==
  (features .resistance .crossMarker {(default : Period) with
  early := 2000, baseHoma := some 2, baseCRP := some 1, homa := some 5})
end PanelAssays

namespace ProspectiveTests
open Validation

def firstMeal : MealHistory.Meal := ⟨"CGMacros",1,1,0,110,5,45,20⟩
def laterMeal := {firstMeal with minute := 120, delta := 100}

#guard MealHistory.forecast {} 10 (some 0) == 10
#guard MealHistory.forecast (MealHistory.update {} 10 20) 5 (some 1) == 10
#guard MealHistory.forecast (MealHistory.update {} 10 20) 5 none == 5
#guard (MealHistory.sequence #[firstMeal, {laterMeal with minute := 119}] #[0,0,0,0]).isNone
#guard (MealHistory.sequence #[firstMeal,laterMeal] #[0,0,0,0]).any fun s =>
  s[1]?.any fun r => r.memory.n == 1 && r.memory.residual == 20
#guard (MealHistory.sequence #[firstMeal,{laterMeal with session := 2}] #[0,0,0,0]).any fun s =>
  s[1]?.any fun r => r.memory.n == 0
#guard (MealHistory.fit #[firstMeal] "CGMacros").isNone
#guard (MealHistory.parse "CGMacros\t1\t1\t0\t110\t5\t0\t20").isNone
#guard (SensorPanel.parse "study\t1\t5\t0\t40\t0\tNA\tNA\t2").any fun p =>
  (SensorPanel.featurePair .full p).isNone && (SensorPanel.featurePair .meal p).isSome
#guard (IncidentDiabetes.parse "NHEFS\t1\t40\t0\t25000000\t7").any fun p =>
  p.event 7 && !p.event 5
#guard (IncidentDiabetes.parse "NLSY79\t1\t43\t0\t25000000\t0").any fun p => !p.event 7
#guard (LongRisk.parse "bad").isNone
#guard LongRisk.event 96 {(default : LongRisk.Exam) with cause := 5, months := 96}
#guard !LongRisk.event 96 {(default : LongRisk.Exam) with cause := 1, months := 97}
#guard !LongRisk.event 96 {(default : LongRisk.Exam) with cause := 2, months := 24}
#guard (LongRisk.fit #[{(default : LongRisk.Exam) with year := 2005}] 96 .food).isNone
#guard (LongRisk.update #[0] #[{(default : LongRisk.Exam) with year := 2007}] 96).isNone
#guard EatingBehavior.relativeLift 100 150 == 0.5

end ProspectiveTests

namespace PersonalTests
open Validation PersonalGlucose

def rule : Rule := ⟨3,15,true,false⟩
def meal : Input := ⟨0,110,5,45,540,none,some 7,none⟩
def first : PersonalTransfer.Record := ⟨"CGMacros",1,1,meal,⟨12,33⟩⟩
def second := {first with x := {meal with minute := 120}}

#guard !(Outcome.mk 40 20).valid
#guard (!{meal with carbs := -1}.valid) && (!{meal with clock := 1440}.valid)
#guard ({meal with active := some 1}).valid
#guard (PersonalTransfer.fit #[first] "CGMacros" .average).isNone
#guard (PersonalTransfer.replay .average #[first,{second with x := meal}]
  #[0,0,0,0] (some 1) rule).isNone
#guard (do
  let f := PersonalTransfer.replay .average
  let original ← f #[first,second] #[0,0,0,0] (some 1) rule
  let changed ← f #[first,{second with y := ⟨100,120⟩}] #[0,0,0,0] (some 1) rule
  let a ← original[1]?
  let b ← changed[1]?
  return a.personal == b.personal && a.pastError == b.pastError && a.history == 1) == some true
#guard (do
  let rows ← PersonalTransfer.replay .peak #[first,{second with person := 2},
    {second with session := 2}] #[0,0,0,0] (some 1) rule
  return rows.all fun p => p.history == 0 && p.personal == p.frozen) == some true
#guard (do
  let prior ← initial rule
  let p ← forecast #[0,0,0,0] rule prior meal
  let learned ← observe p 20
  return learned.adjustment[0]! > 0 && learned.adjustment[1]! < 0 &&
    learned.adjustment[2]! > 0 && learned.covariance[0]! < prior.covariance[0]!) == some true
#guard (CLI.Personal.parseHistory "0\t110\t5\t40\t540\tNA\tNA\tNA\t32\tNA").isNone
#guard (CLI.Personal.parseHistory "0\t110\t5\t40\t540\tNA\tNA\tNA\tNA\tNA").isSome

end PersonalTests

namespace MealContextTests
open Validation MealContext

def input : PersonalGlucose.Input := ⟨0,102,3,44,480,none,some 7,none⟩
def meal : MealContext.Row := ⟨⟨"CGMacros",1,1,input,⟨20,38⟩⟩,⟨some 10,some 5,some 4,none,some 300⟩⟩
def later : MealContext.Row := ⟨⟨"CGMacros",1,1,{input with minute := 240},⟨10,27⟩⟩,
  {meal.extra with protein := some 21}⟩
def block : Calibration := ⟨.mixture,#[0,0,0,0,0],#[5,1,1,1,1]⟩
def fit : PersonalTransfer.Fit := ⟨#[20,1,2,3],some 3,⟨3,15,true,false⟩,30,18⟩

#guard MealPairs.comparable meal later
#guard !MealPairs.comparable meal {later with old := {later.old with person := 2}}
#guard !MealPairs.comparable meal {later with old := {later.old with session := 2}}
#guard !MealPairs.comparable meal {later with extra := meal.extra}
#guard (calibrate #[⟨meal,1⟩] .mixture "CGMacros").isNone
#guard (start fit [block,block]).isNone
#guard (do
  let p ← start fit [block]
  let revised ← learn p input meal.extra 32
  let a ← predict revised later.old.x later.extra
  let b ← predict revised later.old.x {}
  let c ← predict revised later.old.x later.extra
  return a.added.estimate != b.added.estimate && b.added.estimate == b.base.estimate &&
    a.added.estimate == c.added.estimate && a.added.before.count == 1 &&
    (predict revised input meal.extra).isNone) == some true
#guard (do
  let m ← start fit [block]
  let a ← MealPairs.contrast m meal later
  let b ← MealPairs.contrast m {meal with old := {meal.old with y := ⟨0,0⟩}} later
  return a == b) == some true
#guard (ExerciseTiming.predict 120 30 20).isSome
#guard (ExerciseTiming.predict 120 55 20).isNone
#guard (PersonalProcessing.forecast .wholeToBlendedMixedFruit 100).isNone

end MealContextTests

namespace ChallengeTests
open Validation RepeatMeals

def trace : VascularRisk.Vec := #[100,110,120,110,100,95,90,95,100]
def visit : Visit := ⟨"Duke",1,"cereal",0,trace⟩
def another (m : Nat) := {visit with minute := m}
#guard outcome .mean trace == some 2.5
#guard outcome .positive trace == some 600
#guard outcome .peak trace == some 20
#guard (makePairs #[visit,another 100]).isNone
#guard (makePairs #[another 2880,visit,another 1440]).any fun xs =>
  xs.size == 1 && xs[0]!.first.minute == 0 && xs[0]!.second.minute == 1440
#guard (makePairs #[visit,another 1440,another 2880] true).any (fun xs => xs[0]!.second.minute == 2880)
#guard (makePairs #[visit,{(another 1440) with person := 2}]).any Array.isEmpty
#guard (makePairs #[visit,{(another 1440) with food := "other"}]).any Array.isEmpty
#guard (fit #[⟨("Duke",1),5,0,1⟩] "Duke" false).isNone
#guard (contrasts #[⟨("Duke",1),"A",visit,another 1440⟩,
  ⟨("Duke",1),"B",another 2880,another 4320⟩] .mean).any Array.isEmpty
#guard CLI.MealExperiment.signP 5 1 == 7/32
#guard CLI.MealExperiment.signP 2 6 == CLI.MealExperiment.signP 6 2
#guard (CLI.MealExperiment.analyze #[]).isNone
#guard (CLI.MealExperiment.analyze #[⟨1,1,false,.mean,8⟩,⟨1,2,true,.mean,9⟩,
    ⟨2,3,false,.mean,8⟩,⟨2,4,true,.peak,9⟩]).isNone
#guard (MealSequence.predict 180 .cThenVP .vThenPThenC).isSome
#guard (MealSequence.Order.parse "v+v-p").isNone
#guard PriorDay.clockDistance 1430 10 == 20
#guard (PriorDay.dimLightMelatoninPhase 2500 1010).isNone

end ChallengeTests

namespace HierarchyTests
open Validation AdaptiveRepeat

def prior : Prior := ⟨20,-0.5,100,100⟩
#guard prior.share 0 == 0
#guard prior.share 1 == 0.5
#guard prior.share 2 > prior.share 1
#guard prior.radius 2 < prior.radius 1
#guard prior.estimate 1 0 30 10 == 20
#guard ({prior with raw := -1} : Prior).share 1 == 0
#guard (identify #[0,0,1,1,1,0,1,1] false).isNone
#guard (identify #[0,0,1,1,1,1,1,1] false).isNone
#guard (strata #[⟨("Duke",1),5,0,1,2⟩,⟨("Duke",2),1,0,1,1⟩] "Duke").isNone
#guard intervalScore 8 10 == 20
#guard intervalScore 12 10 == 60
#guard (CLI.RepeatForecast.parseVisit .peak "120=-5").isNone
#guard (CLI.RepeatForecast.parseVisit .mean "120=-5").isSome
#guard (CLI.RepeatForecast.parseVisit .positive "120=60000").isNone
#guard (AdaptiveGlucose.fit #[] "Duke" .average).isNone

def meal (who session : Nat) : PersonalTransfer.Record :=
  ⟨"CGMacros",who,session,⟨0,90,0,50,720,none,none,none⟩,⟨11,25⟩⟩
#guard (AdaptiveBands.split #[meal 2 0,meal 1 0,meal 1 1] ["CGMacros"]).any
  (fun (train,cal) => train.size == 1 && cal.size == 2 &&
    train.all (·.person == 2) && cal.all (·.person == 1))
#guard (AdaptiveBands.train .average "BUT-CGM" #[meal 2 0] #[meal 2 1]).isNone
#guard (AdaptiveGlucose.replay .average #[meal 1 0,meal 1 0] ⟨#[25,0,0,0],⟨1,3,15⟩,10⟩).isNone
#guard (AdaptiveGlucose.replay .average #[meal 1 0,meal 1 1] ⟨#[25,0,0,0],⟨1,3,15⟩,10⟩).any
  (fun xs => xs.size == 2 && xs.all (·.history == 0) && xs.all (·.estimate == 25))

end HierarchyTests

namespace PhysiologyTests
open Validation Insulin.OralRecovery

def testCurve : Curve := ⟨95,150,125⟩
#guard testCurve.mean == 133.75
#guard (identify testCurve).any fun r =>
  (r.recovery - 0.0195).abs < 0.000001 && !r.boundary && r.sse < 1
#guard (identify ⟨95,100,0⟩).isNone
#guard (identify ⟨95,80,74⟩).any (·.boundary)
#guard (CLI.Physiology.input ["95","150","125","9"]).any fun x =>
  x.homa.any fun h => (h - 2.111111).abs < 0.000001
#guard (CLI.Physiology.input ["95","150","125","0"]).isNone
#guard (CLI.Physiology.input ["95","150"]).isNone
#guard (Suppression.metwally #[⟨1,"metwally_initial",0,95,120,none⟩]).isNone
def ex : SuppressionTransfer.Case := ⟨.hall,⟨testCurve,none,0.02⟩,122⟩
#guard (SuppressionTransfer.regress (Array.replicate 10 ex) .hall .area).isNone
#guard (SuppressionTransfer.regress (Array.replicate 10 ex) .metwally .homa).isNone
#guard (SuppressionTransfer.regress (Array.replicate 10 ex) .metwally .constant).any
  (fun b => b.size == 1 && (b[0]! - 122).abs < 0.0001)
#guard (TracerIR.fit #[⟨"Lee",1,40,90⟩] "Lee" .hyperbolic).isNone
#guard TracerIR.Rule.linear.predict 15 15 == 50
#guard TracerIR.Rule.hyperbolic.predict 15 15 == 50
#guard (TracerIR.parse "Cold\t1\t40\t30").isNone
#guard (TracerIR.parse "Aging\t1\t40\t112").isSome

def imposed : VascularRisk.Vec := #[40,210,600]
def known : TracerIR.Parameters := ⟨350,18,65,0⟩
#guard (TracerIR.profile ⟨imposed,imposed.map known.expected⟩).k == 350
#guard (TracerIR.profile ⟨imposed,#[20,15,12]⟩).reserve == 0

end PhysiologyTests

namespace InterventionTests
open Validation InterventionIR

def baseline : Assay := ⟨95,11,0.5,2.2⟩
def history : History := ⟨baseline,⟨92,9,0.43,1.9⟩,122,25,-0.4,-0.7,0.40,none⟩
def observation : InterventionIR.Record := ⟨"Bath",1,history,2,111,0.56⟩

#guard (Model.features .liver .resistance history).isNone
#guard (Model.features .joint .resistance history).any (·.size == 13)
#guard (fit #[observation] "Bath" .history .resistance 10).isNone
#guard match report #[observation,observation] with
  | .error msg => msg.contains "Duplicate participant"
  | .ok _ => false
#guard predict .copy .glucose #[0] history == some 122
#guard (predict .joint .glucose #[0] history).isNone
#guard (parseHistory ["95","11","0.5","2.2","92","9","0.43","1.9","122","25","0","0","40","NA"]).isNone
#guard ExpansionIR.signal observation 0 == 0
#guard ExpansionIR.signal {observation with x := {history with fatDelta := 0.7}} 2 == 0
#guard AdiposeLong.trajectory ⟨5,45⟩ #[10,10,10,10,10,10,10] == #[0,0,0,0,0,0,0]
#guard AdiposeLong.suppression #[400,200,100] == AdiposeLong.suppression #[4,2,1]
#guard (AdiposeLong.prepare #[⟨"Bath",1,0,0,5,0.2,none⟩]).isNone
def before : AdiposeLong.Visit := ⟨#[10,30,40,50,45,40,30],#[0,15,35,45,55,60,62],none⟩
def after : AdiposeLong.Visit := ⟨#[12,35,45,55,42,37,35],#[0,10,25,30,35,40,45],none⟩
#guard (AdiposeLong.fit #[⟨"Bath",before,after⟩] "Bath").isNone
#guard (do
  let a ← AdiposeLong.fit #[⟨"Bath",before,after⟩] "Cold"
  let b ← AdiposeLong.fit #[⟨"Bath",before,before⟩] "Cold"
  return a.halfRise == b.halfRise && a.tau == b.tau) == some true

end InterventionTests

namespace TrialTests
open Validation TrialEffects

def sampleA : Sample := #[⟨true,1,6⟩,⟨true,2,7⟩,⟨true,3,8⟩,⟨false,4,4⟩,⟨false,5,5⟩,⟨false,6,6⟩]
def translated (k : Float) := sampleA.map fun r => {r with y := r.y+k}
#guard (estimate sampleA).any (fun b => b.adjusted == 5 && b.slope == 1)
#guard (estimate (translated 50)).any (fun b => b.adjusted == 5)
#guard (estimate (sampleA.map (fun r => {r with active := !r.active}))).any (·.adjusted == -5)
#guard (estimate (arm sampleA true)).isNone
#guard (DietTransport.predict #[⟨"Bath",sampleA⟩] "Bath" #[1,2]).isNone
#guard (DietTransport.predict #[⟨"Bath",sampleA⟩,⟨"Bath",sampleA⟩] "Hall" #[1]).isNone
#guard (DietTransport.predict #[⟨"Bath",sampleA⟩] "Hall" #[]).isNone
#guard (DietTransport.predict #[⟨"Bath",sampleA⟩] "Hall" #[2,3]).any
  (fun p => p.constant == 5 && p.standardized == 5 && p.support == 0)
#guard (CausalExternal.wang [] []).isNone
#guard (CausalExternal.keto []).isNone
#guard (TrialEffects.parse "Hall\t1\tlow\t2\t1").isNone
#guard (PrediabetesTrial.parse "1\tOther\t2\t3").isNone
#guard (TrialEffects.valid #[]) == false
end TrialTests

namespace ModifierTests
open Validation CausalHeterogeneity

def lab : Profile := ⟨95,11,1.3,0.44,23⟩
def active : CausalHeterogeneity.Record := ⟨"Bath",true,lab,1.5⟩
def training := Array.replicate 5 active ++ Array.replicate 4 {active with active := false, outcome := 2}
#guard (fit training "Bath" .joint 10 false).isNone
#guard (fit training "Hall" .joint 10 true).any (fun b =>
  (potential lab .joint b true - 1.5).abs < 1e-8 && (potential lab .joint b false - 2).abs < 1e-8)
#guard (fit (training.push {active with study := "Hall"}) "Other" .homa 10 true).isNone
end ModifierTests

namespace SequentialTests
open Validation SequentialMediation

def key : Path := ⟨"Bath","lower_carb",7,28,"weight","homa"⟩
def testRow : Entry :=
  ⟨key,1,true,#[some 80,some 80,some 79,some 90,some 100,some 9,some 10]⟩
def masked : Entry := {testRow with values := #[some 80,some 80,some 79,some 90,none,some 9,none]}
#guard testRow.complete.isSome && masked.complete.isNone
#guard (do
  let a ← testRow.early
  let b ← masked.early
  return a.x.y == b.x.y && a.m == b.m && b.m == -1) == some true
#guard ({testRow with key := {key with early := 28}} : Entry).complete.isNone
#guard ({testRow with key := {key with horizon := 5}} : Entry).early.isNone
#guard (groups #[testRow,testRow]).isNone
#guard !MediationTransport.compatible key {key with early := 28,horizon := 84}
#guard MediationTransport.compatible key {key with study := "Hall",horizon := 14}
#guard !MediationTransport.compatible key {key with study := "Hall",contrast := "sequence"}
#guard !MediationBridge.eligible key
def exampleFit : Fit := ⟨#[1,2,0,0],#[0,5,0,0],1.5,2⟩
#guard exampleFit.indirect == 3 && exampleFit.direct == 2
#guard exampleFit.atRho 0 == some ⟨3000000,2000000⟩
#guard (exampleFit.atRho 1).isNone && (exampleFit.atRho (-1)).isNone
#guard (exampleFit.atRho (3/5)).any (·.indirect == 0)
#guard exampleFit.forecast ⟨80,1,none⟩ true none == some 5
#guard exampleFit.forecast ⟨80,1,none⟩ true (some 3) == some 5
#guard exampleFit.forecast ⟨80,1,none⟩ true (some 4) == some 6.5

open Sensitivity
#guard binary64 (-0.0) == some 0
#guard binary64 (-1.25) == some (-5/4)
#guard binary64 (Float.ofBits 1) == some (1/(2:Rat)^1074)
#guard (binary64 (1/0)).isNone && (binary64 (0/0)).isNone
#guard decimal (-1) == "-0.000001"
#guard (rounded 0 1 0).isNone
#guard rounded 0 1 2 == some 707107
#guard rounded 0 (-1) 2 == some (-707107)
#guard !(decide (accepts 0 1 2 707106))
#guard !(decide (accepts 0 1 2 (-707107)))
#guard (evaluateFit 1 2 3 (-1) 0).isNone

-- A missing measurement must not trigger arithmetic on the mediator slope.
#guard ({exampleFit with beta := 0/0} : Fit).forecast ⟨80,1,none⟩ true none == some 5
#guard (exampleFit.forecast ⟨80,1,none⟩ true (some (1/0))).isNone

end SequentialTests

-- Almost parallel columns are distinguishable before forming a Gram matrix.
#guard (NutriForm.Statistics.leastSquares
  #[#[1,1],#[1,1.000000001],#[1,0.999999999],#[1,1]]
  #[5,5.000000003,4.999999997,5]).any fun b =>
    (b[0]!-2).abs < 1e-5 && (b[1]!-3).abs < 1e-5
#guard (NutriForm.Statistics.leastSquares #[#[1,2],#[2,4]] #[1,2]).isNone
#guard (NutriForm.Statistics.leastSquares #[] #[]).isNone
#guard (NutriForm.Statistics.leastSquares #[#[1],#[1,2]] #[1,2]).isNone

#guard (NutriForm.Statistics.cholesky #[] #[]).isNone
#guard (NutriForm.Statistics.cholesky #[1,1,1,1] #[1,2]).isNone
#guard (NutriForm.Statistics.cholesky #[4,0,0,1] #[8,3]) == some #[2,3]
#guard (NutriForm.Statistics.cholesky #[1] #[1/0]).isNone
#guard (NutriForm.Statistics.leastSquares #[#[1],#[0/0]] #[1,2]).isNone
#guard (NutriForm.Statistics.leastSquares #[#[1],#[2]] #[1,1/0]).isNone

namespace RegressionTests
open NutriForm.Validation.Regression

private def x : Array (Array Float) := #[#[1,0],#[1,1],#[1,2],#[1,3]]
private def y : Array Float := #[1,3,5,7]

#guard (verifiedOLS x y).isSome
#guard (verify x y #[1,2]).any fun c => c.units 0 == 0 && c.units 1 == 0
-- A one-bit perturbation of 1.0 at 2^-30. Its absolute error in 10^-18
-- units is exactly 931322574.615478515625 and must round outwards.
#guard (verify x y #[1+1/1073741824,2]).any fun c =>
  c.units 0 == 931322575 && c.units 1 == 0
#guard (verify x y #[1,2.0000001]).isNone
#guard (verify x y #[1]).isNone
#guard (verify x y #[1,0/0]).isNone
#guard (verify x #[1,3,5] #[1,2]).isNone
#guard (verify #[#[1,1],#[1,1]] #[3,3] #[1,2]).isNone
#guard (verify #[#[1,1],#[1]] #[3,3] #[1,2]).isNone
#guard (verify #[#[1],#[1/0]] #[3,3] #[3]).isNone
#guard (verify #[] #[] #[]).isNone
-- Even a nearly singular system can have an exactly represented solution.
#guard (verify #[#[1,1],#[1,1+1/1073741824]] #[3,3+2/1073741824] #[1,2]).isSome

-- With x = ±1 and lambda = 2 the intercept remains 3 and the slope
-- shrinks from 2 to 1. Unequal weights change both the target and Hessian.
private def ridgeX : Array (Array Float) := #[#[1,-1],#[1,1]]
#guard (verifyRidge ridgeX #[1,5] #[1,1] 2 #[3,1]).isSome
#guard (verifyRidge ridgeX #[1,5] #[1,1] 2 #[3,2]).isNone
#guard (verifyRidge ridgeX #[1,5] #[1,2] 2 #[3,1]).isNone
#guard (verifyRidge ridgeX #[1,5] #[1,-1] 2 #[3,1]).isNone
#guard (verifyRidge ridgeX #[1,5] #[1] 2 #[3,1]).isNone
#guard (verifyRidge ridgeX #[1,5] #[1,1] 0 #[3,2]).isNone
#guard (verifyRidge #[#[0,1],#[1,1]] #[1,5] #[1,1] 2 #[3,1]).isNone
#guard (verifyRidge #[#[1],#[1]] #[1,5] #[1,3] 10 #[4]).isSome

end RegressionTests

namespace LogisticTests
open NutriForm.Validation.Logistic

private def x : Array (Array Float) := #[#[1,0],#[1,0],#[1,1],#[1,1]]
private def y : Array Float := #[0,1,1,0]
private def w : Array Float := #[1,1,1,1]
#guard (verify x y w 1 #[0,0]).isSome
#guard (verify x y w 1 #[0.001,0]).isNone
#guard (verify x y w 1 #[0,0.001]).isNone
#guard (verify x y w 0 #[0,0]).isNone
#guard (verify x y #[1,0,1,1] 1 #[0,0]).isNone
#guard (verify x #[0,0,0,0] w 1 #[0,0]).isNone
#guard (verify x #[0,0.5,1,0] w 1 #[0,0]).isNone
#guard (verify x y w 1 #[0,1/0]).isNone
#guard (verify #[#[0],#[0]] #[1,0] #[1,1] 1 #[0]).isNone
#guard (bracket 0) == some (1/2,1/2)
#guard (bracket 30).any fun (lo,hi) => 0 < lo && lo ≤ hi && hi < 1 && hi-lo < 1/10^18
#guard (bracket (-30)).any fun (lo,hi) => 0 < lo && lo ≤ hi && hi < 1 && hi-lo < 1/10^18

end LogisticTests

namespace TracerGridTests
open NutriForm.Validation.TracerIR
#guard winningIndex (fun _ => 0) == 1
#guard winningIndex (fun i => 1000 - (i : Rat)) == 1000
#guard (fit #[⟨"Oxford",1,10,50⟩] "Oxford" .hyperbolic).isNone
#guard (fit #[⟨"Oxford",1,10,50⟩] "Aging" .hyperbolic) == some 10
#guard (fit #[⟨"Oxford",1,10,50⟩] "Aging" .linear) == some 10
#guard (fit #[⟨"Oxford",1,10,50⟩] "Aging" .constant) == some 50
#guard (checkParameter (1/10) 0.100001).isNone
end TracerGridTests

namespace LogisticTests
open NutriForm.Validation.Logistic
#guard (do
  let rows := x.zipWith (fun features event => NutriForm.Validation.VascularRisk.Row.mk features event 1) y
  let f ← fit rows 1
  predict f #[1,1]) == some 0.5
#guard (predict ⟨#[0,0],⟨1,1,1,1⟩⟩ #[1,1]).isNone
#guard (predict ⟨#[0,0],⟨1,1,1,1⟩⟩ #[1]).isNone
end LogisticTests

namespace NonnegativeTests
open NutriForm.Validation
private def sample : List (ChallengeNNLS.Row Float) := [⟨1,0,2⟩,⟨0,1,-1⟩]
#guard (ChallengeNNLS.verify sample ⟨2,0⟩).isSome
#guard (ChallengeNNLS.verify sample ⟨2,1⟩).isNone
#guard (ChallengeNNLS.verify sample ⟨2.00001,0⟩).isNone
#guard (ChallengeNNLS.verify sample ⟨1/0,0⟩).isNone
#guard (Disposal.verify [(10,3),(20,18/5),(30,19/5)] [10,20] 10 2 2).isSome
#guard (Disposal.verify [(10,3),(20,18/5),(30,19/5)] [20] 10 2 2).isNone
#guard (Disposal.verify [(10,3),(20,18/5),(30,19/5)] [10] 10 2 2.001).isNone
#guard (Disposal.decode #[1,2,3] #[1,2]).isNone
#guard (PersonalMass.fit []).isNone
#guard (AdiposeLong.fit #[] "Bath").isNone
end NonnegativeTests

namespace PancreasGainTests
open NutriForm.Validation.PancreasTransfer

private def assay (study : String) (id : Nat) (g c i : Float) : AssayChange :=
  ⟨study,id,"fasting","entry-first",g,c,i⟩

#guard (calibrate #[]).isNone
#guard (calibrate #[assay "a" 1 0 2 1]).isNone
#guard (calibrate #[assay "a" 1 1 (1/0) 1]).isNone
#guard (calibrate #[assay "a" 1 1 (-2) 0.5]).any fun g => g.peptide == 0 && g.ratio == -2.5
-- The second study has twice as many rows but equal weight.
#guard (calibrate #[assay "a" 1 1 1 1,assay "b" 1 1 3 1,assay "b" 2 1 3 1]).any
  fun g => g.peptide == 2 && g.ratio == 1

end PancreasGainTests

namespace UncertaintyChecks
open NutriForm.Validation
#guard (EstimateCheck.jackSE #[0,1] 0.5).isSome
#guard (EstimateCheck.jackSE #[0,1] 0.50001).isNone
#guard (EstimateCheck.jackSE #[1] 0).isNone
#guard (EstimateCheck.root (-1) 0).isNone
#guard (EstimateCheck.root 0 0).isSome
#guard (EstimateCheck.root 1 (-1)).isNone
#guard (LesionUncertainty.fitRisk #[]).any (·.predictive == 0.5)
#guard (LesionUncertainty.fitRisk #[⟨1,false,true⟩,⟨1,false,false⟩,⟨2,false,true⟩]).any
  fun r => r.people == 2 && r.predictive == (2:Float)/3
end UncertaintyChecks

namespace IntakeCertificates
open NutriForm.Validation
#guard (PersonalIntake.certifiedLearn (PersonalIntake.init 2) #[1,1] 3).isSome
#guard (PersonalIntake.certifyAdjustment ⟨#[1,0,0,1],#[1,2],#[1,3]⟩).isNone
#guard (PersonalIntake.certifyAdjustment ⟨#[1,0,1,1],#[1,2],#[1,3]⟩).isNone
#guard (AdaptiveIntake.certifiedPredict ⟨10,20,30⟩ {} 1 2000).isSome
#guard (AdaptiveIntake.certifiedPredict ⟨10,20,0⟩ {} 1 2000).isNone
#guard (AdaptiveIntake.certifyPrediction ⟨10,20,30⟩ {} 1 2000 ⟨1999,60⟩).isNone
end IntakeCertificates

namespace TissueChecks
open NutriForm.Validation.TissueKinetics
private def obs : Obs := ⟨"synthetic","one",⟨1,1,[]⟩,2⟩
#guard (checkFit [((obs,2),1)] 1 1 0).isSome
#guard (checkFit [((obs,2),1)] 1 1.01 0).isNone
#guard (checkFit [((obs,2),1)] 1 1 0.1).isNone
#guard (checkFit [((obs,0),1)] 1 0 4).isNone
#guard (checkFit [(({obs with change := -2},2),1)] 1 0 4).isSome
end TissueChecks

namespace SelectionChecks
open NutriForm.Validation.StudySelection
#guard choose 2 (fun n => if n == 1 then #[1,2] else #[1,3]) [0,1] == some 1
#guard choose 2 (fun _ => #[1,2]) [2,1] == some 2
#guard (choose 2 (fun n => if n == 1 then #[1,2] else #[1]) [0,1]).isNone
#guard (checkedMean 1 #[0/0]).isNone
#guard (checkedMean 1 #[-1]).isNone
#guard (checkedMean 0 #[]).isNone
end SelectionChecks
