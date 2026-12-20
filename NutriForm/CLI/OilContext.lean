module
public import NutriForm.Paths
public import NutriForm.Validation.ProcessingTrials
public import NutriForm.Validation.OilHistory
public import NutriForm.Validation.OilContext
public import NutriForm.CLI.VascularRisk

@[expose] public section
namespace CLI.OilContext
open NutriForm.Validation OilContext
open CLI.VascularRisk (whole numeric)

def help := "nutriform diet validate oil-context [history|trials|sample|predictions|odds] [two|matched]"

def header := "year\tstratum\tpsu\tunits\tweight\tage\tmale\teducation\tincome\tincome_missing\tcurrent\tformer\tbmi\tdiabetes\tprior\tkcal\tsat\tfiber\tsodium\tsugar\tp182\tmonths\tcause\toil\tsoy\tsun\tcapped\tlabeled_oil\tunknown_oil\tupf\tunclassified\tunmapped\tsoft\tdrinks\tmeat"

def parse (line : String) : Option Diet := do
  let (first,last) := (line.splitOn "\t").splitAt 17
  let [y,h,j,k,w,a,m,e,i,r,c,f,b,d,p,z,s] := first | none
  let [g,t,q,l,u,v,o,sy,su,cp,mo,uo,upf,unknownStr,um,ex,dr,mt] := last | none
  let [year,stratum,psu,units,months,cause] ← [y,h,j,k,u,v].mapM whole | none
  let [weight,age,male,education,income,missingIncome,current,former,bmi,diabetes,prior,kcal,sat] ←
    [w,a,m,e,i,r,c,f,b,d,p,z,s].mapM numeric | none
  let [fiber,sodium,sugar,p182,oil,soy,sun,capped,markedOil,unknownOil,marked,
       unknown,unmatched,soft,drinks,meat] ←
    [g,t,q,l,o,sy,su,cp,mo,uo,upf,unknownStr,um,ex,dr,mt].mapM numeric | none
  guard ([2005,2007,2009].contains year && stratum > 0 && units ≥ 2 && units ≤ 3 &&
    psu > 0 && psu ≤ units && weight > 0 && age ≥ 40 && age < 80 &&
    [male,missingIncome,current,former,diabetes,prior].all (fun n => n == 0 || n == 1) &&
    current+former ≤ 1 && bmi > 0 && education ≥ 1 && education ≤ 5 && kcal > 0 &&
    (months ≥ 96 || cause != 0) && cause ≤ 10 && marked+unknown ≤ kcal+1 &&
    soft ≤ kcal+1 && unmatched ≤ unknown && capped ≤ oil+0.000001 && soy+sun ≤ oil+0.000001 &&
    markedOil+unknownOil ≤ oil+0.000001)
  return ⟨year,stratum,psu,units,weight,age,male,education,income,missingIncome,
    current,former,bmi,diabetes,prior,kcal,sat,fiber,sodium,sugar,p182,months,cause,
    oil,soy,sun,capped,markedOil,unknownOil,marked,unknown,unmatched,soft,drinks,meat⟩

def history : List String := Id.run do
  let mut out := ["US period | salad and cooking oils (lb/person/year) | age-adjusted heart deaths per 100,000"]
  for p in OilHistory.series do
    out := out ++ [s!"{p.years} | {number p.oils} | {number p.heart}"]
  for lag in [:4] do
    out := out ++ [s!"Oil up and mortality down, lag {lag} period(s) · {OilHistory.contrary lag}/{8-lag} transitions"]
  return out ++ ["Availability is a broad oil category. Mortality is distinct from incidence. These data cannot identify a causal effect."]

def sampleReport (a : Array Diet) : List String :=
  describe a "All" ++ describe (a.filter (·.year < 2009)) "Train 2005-08" ++
  describe (a.filter (·.year == 2009)) "Test 2009-10"

def report (a : Array Diet) (mode : String) : Option (List String) := do
  if mode == "sample" then return sampleReport a
  let train := a.filter (·.year < 2009)
  let test := a.filter (·.year == 2009)
  let restricted := a.filter fun r => r.kcal ≥ 500 && r.kcal ≤ 5000 && r.prior == 0
  if mode == "odds" then
    return ["sample,n,model,term,log_odds,se,odds_ratio,normal_low,normal_high"] ++
      (← oddsRows train "earlierHeart" false) ++ (← oddsRows test "laterHeart" false) ++
      (← oddsRows a "pooledHeart" false) ++ (← oddsRows restricted "restrictedHeart" false) ++
      (← oddsRows a "pooledAllCause" true)
  guard (mode == "predictions")
  return ["endpoint,n_train,n_test,model,reference,observed_pct,predicted_pct,auc,brier_x1000,gain_x1000,paired_se_x1000"] ++
    (← forecastRows a "heart" false) ++ (← forecastRows restricted "restrictedHeart" false) ++
    (← forecastRows a "allCause" true)

def run (args : List String) : IO UInt32 := do
  if args == [] || args == ["history"] then
    for s in history do IO.println s
    return 0
  if args == ["trials"] then
    let suite := ProcessingTrials.intake
    let some (_,score) := Benchmark.assess suite | do
      IO.eprintln "Cannot score the held-out UPF intake trials against the Hall 2019 fit."
      return 1
    IO.println "Ad libitum intake, UPF minus comparator in kcal/day. Fit on Hall 2019."
    for r in suite.test do
      IO.println s!"{r.study} observed {number r.observed}, predicted {number r.predicted}, absolute error {number r.error}"
    IO.println s!"MAE no change {number score.baseline}, trial estimate {number score.model}. {suite.assumptions}"
    IO.println s!"Within UPF, slower vs faster eating {number ProcessingTrials.slowerMinusFaster} kcal/day in a separate trial."
    IO.println "These experiments do not estimate oil-specific cardiovascular risk."
    return 0
  let two := args.length == 2 && args[1]? == some "two"
  let matched := args.length == 2 && args[1]? == some "matched"
  let [mode] := (if two || matched then args.take 1 else args) | do IO.eprintln help; return 2
  unless ["sample","odds","predictions"].contains mode do IO.eprintln help; return 2
  let file := (← NutriForm.Paths.data "build/oil-context/") ++ if two then "two.tsv" else if matched then "matched.tsv" else "cohort.tsv"
  unless ← System.FilePath.pathExists file do
    let option := if two then " --two-days" else if matched then " --matched-day-one" else ""
    IO.eprintln s!"{file}: missing oil-context cohort. Run python3 scripts/prepare_oil_context.py{option}."
    return 2
  let lines := (← IO.FS.readFile file).trimAscii.toString.splitOn "\n"
  unless lines.head? == some header do IO.eprintln s!"{file}:1: unexpected oil-context cohort columns"; return 2
  let mut people := #[]
  for line in lines.drop 1 do
    let some r := parse line | do IO.eprintln s!"{file}:{people.size+2}: invalid oil-context record"; return 2
    people := people.push r
  for year in [2005,2007,2009] do
    unless people.any (·.year == year) do
      IO.eprintln s!"{file}: missing survey cycle {year}"
      return 2
  let some output := report people mode | do
    IO.eprintln s!"{file}: cannot fit the {mode} models. Check event coverage and model convergence."
    return 1
  for s in output do IO.println s
  return 0

end CLI.OilContext
