module
public import NutriForm.Validation.FeedingPanel
public import NutriForm.Validation.FluidComposition
public import NutriForm.Food.Processing

/-! No fitted participant-level parameters here. The first seven days supply
    prospective inputs to two independently calibrated mechanistic models. -/
@[expose] public section
namespace NutriForm.Validation.FluidPanel
open FeedingPanel FluidComposition

def rounded (x : Float) : Rat := ((x*100 + 0.5).toUInt64.toNat : Rat)/100

structure Forecast where
  oldKg : Float
  newKg : Float
  oldFat : Float
  newFat : Float

/-- Morning day 7 to morning day 14 is the increment after six to thirteen
    completed days. Use the nominal 14-day period for the final DXA outcome. -/
def forecast (p : Period) (mult : Rat) : Option Forecast := do
  guard (mult > 0 && [p.ree,p.early,p.sodium,p.carb,p.fat].all (fun v => v.isFinite && v > 0 && v < 100000))
  let maintenance := mult * rounded p.ree
  let b : Baseline := ⟨maintenance,maintenance/8,3500,rounded p.fat⟩
  let d : Intake := ⟨rounded p.early,rounded (p.carb/4),rounded p.sodium⟩
  let days := run b (State.rested b) (List.replicate 14 d)
  let delta ← (do
    let a ← days[5]?
    let z ← days[12]?
    pure ((z.closing.massChange b).weightKg - (a.closing.massChange b).weightKg))
  let fat := ((← days[13]?).closing.massChange b).fatKg
  let old := AdaptiveEnergy.run .rested (List.replicate 14 (d.kcal-maintenance))
  let oldDelta := (← old[12]?).closing.mass.weightKg - (← old[5]?).closing.mass.weightKg
  let oldFat := (← old[13]?).closing.mass.fatKg
  let f := Food.Processing.toFloat
  -- Subtract and round in the rational domain before converting large ratios.
  let kg := fun (x : Rat) => f ((((x*1000000+1/2).floor : Int) : Rat)/1000000)
  return ⟨kg oldDelta,kg delta,kg oldFat,kg fat⟩

def report (data : Panel) : Option (List String) := do
  let mut out := ["study,outcome,maintenance_multiplier,first_only,people,periods,zero_mae,adaptive_mae,fluid_mae,paired_gain_se"]
  for source in [true,false] do
    let all := data.filter (·.upf == source)
    for mult in [(1.5 : Rat),1.3,1.7] do
      let values ← all.mapM fun r => do return (r,← forecast r mult)
      for first in [false,true] do
        for isFat in [false,true] do
          let pairs := values.filter fun (p,_) =>
            (!first || p.phase == 1) && (!isFat || p.fatChange.isSome)
          let ids := people (pairs.map Prod.fst)
          guard (ids.length > 1)
          let avg := fun (loss : Period → Forecast → Float) =>
            mean ((ids.map fun id =>
              mean ((pairs.filter (fun (r,_) => r.person == id)).map (fun (r,y) => loss r y))).toArray)
          let target := if isFat then Outcome.fat else Outcome.weight
          let estimate := fun f => if isFat then Forecast.newFat f else Forecast.newKg f
          let reference := fun f => if isFat then Forecast.oldFat f else Forecast.oldKg f
          let error := fun (g : Forecast → Float) p f => (actual target p - g f).abs
          let old := avg (error reference)
          let newLoss := avg (error estimate)
          let gains := ids.map fun id =>
            mean ((pairs.filter (fun (r,_) => r.person == id)).map fun (r,y) =>
              error reference r y - error estimate r y)
          let n := Float.ofNat ids.length
          let se := ((gains.map fun x => (x-(old-newLoss))*(x-(old-newLoss))).sum/(n*(n-1))).sqrt
          let label := if source then "UPF" else "LCLF"
          out := out ++ [s!"{label},{target.label},{Food.Processing.toFloat mult},{first},{ids.length},{pairs.size},{avg (error (fun _ => 0))},{old},{newLoss},{se}"]
  return out

end NutriForm.Validation.FluidPanel
