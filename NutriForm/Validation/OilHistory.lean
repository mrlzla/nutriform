module
public import Std

/-! A descriptive test of timing in the US. USDA table 1c per-capita
    availability (lb/year) and NCHS 6rkc-nb2q mean annual age-adjusted
    heart-disease death rates per 100,000. See docs/OIL_CONTEXT.md. -/
@[expose] public section
namespace NutriForm.Validation.OilHistory

structure Period where
  years : String
  oils : Rat
  butter : Rat
  margarine : Rat
  shortening : Rat
  heart : Rat
  deriving Repr, DecidableEq

def series : List Period := [
  ⟨"1909-19", 2.1,16.8,1.9,9.5,351⟩,
  ⟨"1920-29", 4.2,17.4,2.3,8.3,425.75⟩,
  ⟨"1930-39", 5.9,17.6,2.5,10.3,505.22⟩,
  ⟨"1940-49", 7.1,12.6,4.1,9.5,548.01⟩,
  ⟨"1950-59", 9.7,8.9,8,10.9,565.17⟩,
  ⟨"1960-69", 13.8,6.5,9.9,14.6,542.41⟩,
  ⟨"1970-79", 20.2,4.7,11.2,17.4,449.99⟩,
  ⟨"1980-89", 25.2,4.6,10.9,20.4,374.63⟩,
  ⟨"1990-99", 29.4,4.5,9.7,22.5,295.52⟩]

def changes (read : Period → Rat) : List Rat :=
  List.zipWith (fun a b => read b-read a) series series.tail

/-- Count transitions with rising oil availability and falling death rates.
    Positive lag pairs an earlier exposure change with a later mortality change. -/
def contrary (lag : Nat) : Nat :=
  ((changes Period.oils).zip ((changes Period.heart).drop lag)).countP fun (a,b) =>
    decide (0 < a ∧ b < 0)

def changePercent (start finish : Rat) : Rat := 100*(finish/start-1)

theorem trend_break :
    series.length = 9 ∧ (changes Period.oils).all (· > 0) = true ∧
    [0,1,2,3].map contrary = [4,4,4,4] := by decide +kernel

end NutriForm.Validation.OilHistory
