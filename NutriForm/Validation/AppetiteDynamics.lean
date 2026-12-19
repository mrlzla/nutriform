module
public import NutriForm.Validation.Benchmark
meta import NutriForm.Validation.Benchmark

@[expose] public section
namespace NutriForm.Validation.AppetiteDynamics
open Benchmark

inductive Hormone
  | glp1 | pyy | cck | ghrelin | leptin
  deriving Repr, DecidableEq

def Hormone.label : Hormone → String
  | .glp1 => "GLP-1"
  | .pyy => "PYY"
  | .cck => "CCK"
  | .ghrelin => "ghrelin"
  | .leptin => "leptin"

def percentChange (before after : Rat) : Rat := 100 * (after / before - 1)

def throughOrigin (points : List (Rat × Rat)) : Rat :=
  (points.map fun (x,y) => x*y).sum / (points.map fun (x,_) => x*x).sum

structure HormoneVisit where
  study : String
  visit : String
  hormone : Hormone
  weightLossPct : Rat
  fastingBefore : Rat
  fastingAfter : Rat
  deriving Repr

def sumithran (h : Hormone) (initial week10 week62 : Rat) : List HormoneVisit :=
  [⟨"Sumithran 2011","week 10",h,100*13.5/96.3,initial,week10⟩,
   ⟨"Sumithran 2011","week 62",h,100*7.9/96.3,initial,week62⟩]

/-- Fasting concentration means from Supplementary Table 1, same completer weight reference. -/
def hormoneCalibration : List HormoneVisit :=
  sumithran .glp1 19.8 15.8 23.9 ++
  sumithran .pyy 71.7 54.0 54.5 ++
  sumithran .cck 1.7 1.2 1.6 ++
  sumithran .ghrelin 127 184.1 152.9 ++
  sumithran .leptin 32.6 11.5 20.7

def coutinho (h : Hormone) (initial week4 year1 year2 : Rat) : List HormoneVisit :=
  [⟨"Coutinho 2018","week 4",h,3.5,initial,week4⟩,
   ⟨"Coutinho 2018","year 1",h,8.1,initial,year1⟩,
   ⟨"Coutinho 2018","year 2",h,8.4,initial,year2⟩]

/-- Coutinho Table 3, DeBenedictis Table 2, and Kissileff Table 1 (placebo at reduced weight). -/
def hormoneHoldout : List HormoneVisit :=
  coutinho .glp1 11.5 11.4 11.2 12.2 ++
  coutinho .pyy 61.3 64.7 64.5 65.4 ++
  coutinho .cck 1.0 1.3 1.1 1.4 ++
  coutinho .ghrelin 53.1 55.6 59.7 59.2 ++
  [⟨"DeBenedictis 2020","week 13",.ghrelin,17,101.8,174.3⟩,
   ⟨"DeBenedictis 2020","year 1",.ghrelin,17,101.8,167.6⟩,
   ⟨"Kissileff 2012","reduced weight plus placebo",.leptin,
     100*(128.1-109.2)/128.1,57.0,45.8⟩]

def hormonePoints (h : Hormone) : List (Rat × Rat) :=
  (hormoneCalibration.filter (·.hormone == h)).map fun v =>
    (v.weightLossPct, percentChange v.fastingBefore v.fastingAfter)

def fastingSlope (h : Hormone) : Rat := throughOrigin (hormonePoints h)

/-- Cohort-level fasting concentration change in percent, conditional on measured
    percent body weight lost from baseline at this visit. -/
def fastingChange (h : Hormone) (weightLossPct : Rat) : Rat :=
  max (-100) (fastingSlope h * weightLossPct)

def hormoneRow (v : HormoneVisit) : Row :=
  let center := fastingChange v.hormone v.weightLossPct
  let scenarios := (hormonePoints v.hormone).map fun (loss, change) =>
    max (-100) (change / loss * v.weightLossPct)
  ⟨v.study, v.hormone.label ++ " " ++ v.visit,
    percentChange v.fastingBefore v.fastingAfter, 0, center,
    scenarios.foldl min center, scenarios.foldl max center⟩

def hormoneSuite : Suite :=
  ⟨"Longitudinal appetite hormones", "Fasting hormone change from study baseline",
    "%", "Unchanged concentration", "Separate weight-loss response per hormone",
    hormoneCalibration.map hormoneRow, hormoneHoldout.map hormoneRow,
    "Ratios of cohort means conditional on observed weight loss. Bounds transfer each calibration visit separately. Assays and interventions differ."⟩

/-- Peak-normalized response to an isolated meal. The delayed rise and
    clearance are empirical parameters, in minutes. Negative gains represent suppression. -/
structure MealResponse where
  delayMinutes : Nat
  peakMinutes : Nat
  changeAtPeak : Rat
  deriving Repr

def MealResponse.at (response : MealResponse) (minutes : Nat) : Rat :=
  let t : Rat := (minutes - response.delayMinutes : Nat)
  let peak : Rat := max 1 response.peakMinutes
  response.changeAtPeak * 4 * peak * t / (peak + t)^2

/-- Sum signed meal excursions after the specified meal times and add the
    fasting trajectory. Caller supplies assay- and meal-specific responses in percent. -/
def hormoneAt (h : Hormone) (weightLossPct : Rat) (meals : List (Nat × MealResponse))
    (clockMinute : Nat) : Rat :=
  let acute := if h == .leptin then 0 else
    (meals.map fun (mealTime,response) =>
      if mealTime ≤ clockMinute then response.at (clockMinute - mealTime) else 0).sum
  max (-100) (fastingChange h weightLossPct + acute)

structure AcuteSample where
  study : String
  hormone : Hormone
  minutes : Nat
  wheyGrams : Rat
  fasting : Rat
  measured : Rat
  deriving Repr

def acutePair (h : Hormone) (minutes : Nat) (fasting low high : Rat) : List AcuteSample :=
  [⟨"Giezenaar 2018",h,minutes,30,fasting,low⟩,
   ⟨"Giezenaar 2018",h,minutes,70,fasting,high⟩]

/-- Giezenaar Table 2 protein load means and reported pooled fasting values.
    The GLP-1 fasting reference weights seven men and eight women. -/
def acuteCalibration : List AcuteSample :=
  let glpBaseline := (7*20.6+8*16.5)/15
  acutePair .glp1 60 glpBaseline 29 32 ++ acutePair .glp1 180 glpBaseline 28 38 ++
  acutePair .cck 60 3.3 5.4 6.2 ++ acutePair .cck 180 3.3 3.4 5.3 ++
  acutePair .ghrelin 60 1507 1230 1165 ++ acutePair .ghrelin 180 1507 1633 1085

def acuteSeries (study : String) (h : Hormone) (grams initial : Rat)
    (series : List (Nat × Rat)) : List AcuteSample :=
  series.map fun (minutes,change) => ⟨study,h,minutes,grams,initial,initial+change⟩

/-- Almario reports changes in the whey arm in Results. Sukkar Table 1
    reports concentrations following an 8 g whey and glucomannan supplement. -/
def acuteHoldout : List AcuteSample :=
  acuteSeries "Almario 2017" .glp1 21 29.7 [(30,21.1),(60,29.1),(120,12.3)] ++
  acuteSeries "Almario 2017" .ghrelin 21 62.4 [(15,0.5),(30,-2.1),(60,-6.4),(120,-1.8)] ++
  acuteSeries "Sukkar 2013" .glp1 8 6.16 [(15,0.64),(30,0.78),(90,0.95),(180,0.61)] ++
  acuteSeries "Sukkar 2013" .cck 8 1.1 [(15,0.07),(30,0.07),(90,0.20),(180,0.06)]

def wheyPulsePeak : Hormone → Nat
  | .glp1 => 120
  | .cck => 45
  | _ => 60

def doseFraction (grams : Rat) : Rat :=
  let g := max 0 grams
  g / (30 + g)

def acuteFeatures (h : Hormone) (peak : Nat) : List (Rat × Rat) :=
  (acuteCalibration.filter (·.hormone == h)).map fun sample =>
    (doseFraction sample.wheyGrams * (MealResponse.mk 0 peak 1).at sample.minutes,
      percentChange sample.fasting sample.measured)

/-- Acute calibration from a liquid whey challenge. PYY gain must be supplied
    by the caller when invoking hormoneAt. Leptin uses only the slower trajectory. -/
def wheyPulse (h : Hormone) (grams : Rat) : Option MealResponse := do
  guard (h != .pyy && h != .leptin)
  let peak := wheyPulsePeak h
  return ⟨0,peak,doseFraction grams * throughOrigin (acuteFeatures h peak)⟩

def acuteHormoneRow (sample : AcuteSample) : Row :=
  let center := ((wheyPulse sample.hormone sample.wheyGrams).map
    (·.at sample.minutes)).getD 0
  let scenarios := [wheyPulsePeak sample.hormone / 2, 2 * wheyPulsePeak sample.hormone]
  let predictions := scenarios.map fun peak =>
    (MealResponse.mk 0 peak
      (doseFraction sample.wheyGrams * throughOrigin (acuteFeatures sample.hormone peak))).at
      sample.minutes
  ⟨sample.study,s!"{sample.hormone.label} at {sample.minutes} min, {sample.wheyGrams} g whey",
    percentChange sample.fasting sample.measured,0,center,
    predictions.foldl min center,predictions.foldl max center⟩

def acuteHormoneSuite : Suite :=
  ⟨"Postprandial whey hormone response", "Percent change from fasting after a whey preload",
    "%", "Unchanged concentration", "Dose-scaled hormone pulses",
    acuteCalibration.map acuteHormoneRow,acuteHoldout.map acuteHormoneRow,
    "Within-whey-arm excursions from the reported fasting means. Bounds refit gains with peak times halved or doubled. Protocols and assays differ."⟩

inductive EssentialAA
  | histidine | isoleucine | leucine | lysine | methionine
  | phenylalanine | threonine | tryptophan | valine
  deriving Repr, DecidableEq

def essentialAminoAcids : List EssentialAA :=
  [.histidine,.isoleucine,.leucine,.lysine,.methionine,
   .phenylalanine,.threonine,.tryptophan,.valine]

structure ProteinServing where
  grams : Rat
  aminoGramsPerGramProtein : EssentialAA → Rat
  peakMinutes : Nat
  systemicRecovery : Rat

/-- Cumulative fraction reaching the sampled circulation. The derivative
    peaks at the input time. Recovery is the asymptote, supplied by the caller. -/
def ProteinServing.appeared (serving : ProteinServing) (aa : EssentialAA) (minutes : Nat) : Rat :=
  let t : Rat := minutes
  let peak : Rat := max 1 serving.peakMinutes
  max 0 serving.grams * max 0 (min 1 (serving.aminoGramsPerGramProtein aa)) *
    max 0 (min 1 serving.systemicRecovery) * t^2 / (t^2 + 3*peak^2)

/-- New amino-acid appearance over a moving window, expressed in grams.
    The weights are supplied by the caller. Equal weights use total EAA mass. -/
def ProteinServing.signal (s : ProteinServing) (weights : EssentialAA → Rat)
    (window minutes : Nat) : Rat :=
  (essentialAminoAcids.map fun aa =>
    weights aa * (s.appeared aa minutes - s.appeared aa (minutes - window))).sum

def hallWhey : EssentialAA → Rat
  | .histidine => 16/762 | .isoleucine => 84/762 | .leucine => 105/762
  | .lysine => 91/762 | .methionine => 16/762 | .phenylalanine => 31/762
  | .threonine => 62/762 | .tryptophan => 21/762 | .valine => 60/762

def hallCasein : EssentialAA → Rat
  | .histidine => 32/850 | .isoleucine => 58/850 | .leucine => 101/850
  | .lysine => 83/850 | .methionine => 30/850 | .phenylalanine => 54/850
  | .threonine => 46/850 | .tryptophan => 14/850 | .valine => 74/850

def palWhey : EssentialAA → Rat
  | .histidine => 1.1/90 | .isoleucine => 6.8/90 | .leucine => 9.5/90
  | .lysine => 8.5/90 | .methionine => 2.3/90 | .phenylalanine => 2.5/90
  | .threonine => 6.6/90 | .tryptophan => 2.1/90 | .valine => 5.8/90

def palCasein : EssentialAA → Rat
  | .histidine => 2.9/90.5 | .isoleucine => 4.8/90.5 | .leucine => 8.2/90.5
  | .lysine => 7.1/90.5 | .methionine => 3/90.5 | .phenylalanine => 4.9/90.5
  | .threonine => 4/90.5 | .tryptophan => 0.9/90.5 | .valine => 6/90.5

/-- The whey/casein population means from Gorissen Table 1 anchor the peak
    times. Those data track dietary phenylalanine; transferring to all EAAs is an assumption. -/
def wheyServing (grams : Rat) (profile : EssentialAA → Rat) : ProteinServing :=
  ⟨grams,profile,49,1⟩

def caseinServing (grams : Rat) (profile : EssentialAA → Rat) : ProteinServing :=
  ⟨grams,profile,96,1⟩

def sourceContrast (whey casein : ProteinServing) (atMinutes : Nat) : Rat :=
  whey.signal (fun _ => 1) 60 atMinutes - casein.signal (fun _ => 1) 60 atMinutes

def hallContrast : Rat := sourceContrast (wheyServing 48 hallWhey)
  (caseinServing 48 hallCasein) 90

/-- Positive displacement means lower subsequent energy intake after whey. -/
def sourceDisplacementKJ (whey casein : ProteinServing) (atMinutes : Nat) : Rat :=
  (4537-3676) / hallContrast * sourceContrast whey casein atMinutes

def hallMeal : Row :=
  let y := sourceDisplacementKJ (wheyServing 48 hallWhey) (caseinServing 48 hallCasein) 90
  ⟨"Hall 2003","buffet after 90 min",4537-3676,0,y,y,y⟩

/-- Abou-Samra reports 110% compensation for casein and 62% for whey
    after 20 g (80 kcal) preloads. Its product amino-acid profiles are unavailable. -/
def sourceAcuteSuite : Suite :=
  let y := sourceDisplacementKJ (wheyServing 20 hallWhey) (caseinServing 20 hallCasein) 30
  ⟨"Protein source and acute eating", "Casein minus whey next-meal energy", "kJ",
    "Equal protein dose and no source effect", "Recent EAA appearance",
    [hallMeal], [⟨"Abou-Samra 2011","meal after 30 min",(0.62-1.10)*80*4.184,0,y,y,y⟩],
    "Hall composition supplied for the independent trial as a proxy. Equal EAA weighting and a 60-minute window are modeling assumptions."⟩

/-- Test the transfer assumption that the sum of two acute responses survives
    compensation over a whole day. Pal Table 3 supplies baseline-adjusted contrasts. -/
def sourceLongitudinalSuite : Suite :=
  let whey := wheyServing 27 palWhey
  let casein := caseinServing 27 palCasein
  let center := sourceDisplacementKJ whey casein 240 + sourceDisplacementKJ whey casein 30
  let row := fun visit caseinIntake wheyIntake =>
    ⟨"Pal 2014",visit,(caseinIntake-7072.6)-(wheyIntake-7770.4),0,center,
      min 0 center,max 0 center⟩
  ⟨"Protein source and repeated supplementation", "Casein minus whey energy displacement",
    "kJ/day", "No persistent source effect", "Sum of two Hall-calibrated meal responses",
    [ { hallMeal with arm := "90 min buffet contrast used as daily intake proxy" } ],
    [row "week 6" 6564.7 7353.2,row "week 12" 6721.9 7507.0],
    "Calibration uses one acute buffet as a daily intake proxy. The excluded 12-week study uses food diaries. Bounds vary the fraction of acute effects retained after daily compensation from zero to one."⟩

structure ProteinDietArm where
  study : String
  days : Nat
  proteinPct : Rat
  intake : Rat
  referenceIntake : Rat
  deriving Repr

/-- Intake is MJ/day except for Gosby, whose Table 1 gives four-day totals for both arms. -/
def leverageCalibration : List ProteinDietArm :=
  [⟨"Gosby 2011",4,10,41.45,37.11⟩,⟨"Gosby 2011",4,25,37.07,37.11⟩]

def leverageHoldout : List ProteinDietArm :=
  [⟨"Martens 2013",12,5,9.33,9.62⟩,⟨"Martens 2013",12,30,7.21,9.62⟩,
   ⟨"Martens 2014 beef",12,5,9.48,9.30⟩,⟨"Martens 2014 beef",12,30,8.73,9.30⟩]

def leveragePredictor (proteinPct : Rat) : Rat := (15-proteinPct)/15

def leveragePoints : List (Rat × Rat) :=
  leverageCalibration.map fun p =>
    (leveragePredictor p.proteinPct, percentChange p.referenceIntake p.intake)

def leverageSlope : Rat := throughOrigin leveragePoints

/-- Predicted relative energy change from a matched 15%-protein control diet.
    Input is percentage of dietary energy from protein, in [0,100]. -/
def leverageChange (proteinPct : Rat) : Option Rat := do
  guard (0 ≤ proteinPct && proteinPct ≤ 100)
  return max (-100) (leverageSlope * leveragePredictor proteinPct)

def leverageRow (p : ProteinDietArm) : Row :=
  let x := leveragePredictor p.proteinPct
  let y := leverageSlope*x
  let scenarios := leveragePoints.map fun (d,e) => x*e/d
  ⟨p.study,s!"{p.days} days at {p.proteinPct}% protein",
    percentChange p.referenceIntake p.intake,0,y,
    scenarios.foldl min y,scenarios.foldl max y⟩

def leverageSuite : Suite :=
  ⟨"Partial protein leverage", "Ad libitum energy intake change from the 15% protein arm",
    "%", "Constant energy intake", "Linear-response partial protein leverage",
    leverageCalibration.map leverageRow,leverageHoldout.map leverageRow,
    "Four-day controlled crossover slope transferred to two 12-day trials. Bounds fit each of the two training contrasts separately."⟩

def suites : Option (List Benchmark.Suite) := do
  let results := [hormoneSuite,acuteHormoneSuite,sourceAcuteSuite,sourceLongitudinalSuite,leverageSuite]
  guard (results.all Suite.valid)
  return results

#guard suites.isSome
#guard fastingChange .leptin 0 == 0
#guard fastingChange .ghrelin 10 > 0
#guard (MealResponse.mk 10 60 15).at 70 == 15
#guard (MealResponse.mk 10 60 15).at 5 == 0
#guard hormoneAt .leptin 5 [(0,⟨0,60,15⟩)] 60 == fastingChange .leptin 5
#guard (wheyPulse .leptin 30).isNone
#guard ((wheyPulse .glp1 30).map (·.at 60)).getD 0 > 0
#guard (wheyServing 48 hallWhey).appeared .leucine 0 == 0
#guard (wheyServing 48 hallWhey).appeared .leucine 60 >
  (caseinServing 48 hallCasein).appeared .leucine 60
#guard leverageChange 15 == some 0
#guard (leverageChange (-1)).isNone
#guard ((score hormoneSuite.test).map Scores.nStudies) == some 3
#guard ((score leverageSuite.test).map Scores.nStudies) == some 2

end NutriForm.Validation.AppetiteDynamics
