module
public import NutriForm.Food.Catalog

/-! Variety, refinery treatment and repeated heating are different exposures.
The process data are specific to their measured samples. -/
@[expose] public section
namespace NutriForm.Food.Sunflower

def conventionalID := "us171025"
def highOleicID := "us172338"
def partiallyHydrogenatedID := "us172328"

structure Assay where
  oleicPct : Rat
  linoleicPct : Rat
  tocopherolsMgKg : Rat
  sterolsMgPer100 : Rat
  deriving Repr, DecidableEq

/-- PMID 35164180, Tables 1 and 3. Total tocopherols, not α-tocopherol. -/
def crude : Assay := ⟨2634/100,6158/100,76482/100,27478/100⟩
def refined : Assay := ⟨2806/100,6045/100,69967/100,22112/100⟩

def Assay.tocopherols (s : Assay) (grams : Rat) := s.tocopherolsMgKg * grams / 1000
def Assay.sterols (s : Assay) (grams : Rat) := s.sterolsMgPer100 * grams / 100

/-- DOI 10.1002/lipd.70052. The test oil was a blend with palm olein. -/
def initialPolarPct : Rat := 72/10
def heatedPolarPct : Rat := 238/10

def report (grams : Rat) : IO UInt32 := do
  if grams ≤ 0 then
    IO.eprintln "Supply positive oil grams."
    return 2
  let fmt := CLI.IR.fmt
  IO.println s!"Oil composition per {fmt grams} g. USDA reference foods, processing history unspecified unless labeled."
  IO.println "Oil | saturated g | monounsaturated g | polyunsaturated g"
  for (id,label) in [(conventionalID,"Sunflower, linoleic"),(highOleicID,"Sunflower, high oleic"),
      ("us171413","Olive oil"),("us173430","Butter"),(partiallyHydrogenatedID,"Partially hydrogenated sunflower, excluded from LDL swaps")] do
    let some p ← lookup id | do IO.eprintln s!"Missing or malformed oil profile {id}"; return 1
    let some x := p.portion grams | do IO.eprintln s!"Invalid serving for {id}"; return 1
    let some fs := ["sfa","mufa","pufa"].mapM (fun k => (x.read k .g).numeric) | do
      IO.eprintln s!"{id}: missing numeric saturated, monounsaturated or polyunsaturated fat values"
      return 1
    IO.println (label ++ " | " ++ String.intercalate " | " (fs.map fmt))
  IO.println "\nSeparate industrial sunflower samples, PMID 35164180. No adjustment of retail records."
  IO.println "Stage | oleic % | linoleic % | total tocopherols mg | phytosterols mg"
  for (name,s) in [("Crude",crude),("Refined",refined)] do
    let data := [s.oleicPct,s.linoleicPct,s.tocopherols grams,s.sterols grams]
    IO.println (name ++ " | " ++ String.intercalate " | " (data.map fmt))
  IO.println s!"Separate frying experiment on a sunflower/palm blend: total polar compounds {fmt initialPolarPct}% to {fmt heatedPolarPct}% after repeated heating."
  IO.println "No process-specific LDL or cardiovascular risk coefficient is identified. See docs/OILS.md."
  return 0
end NutriForm.Food.Sunflower
