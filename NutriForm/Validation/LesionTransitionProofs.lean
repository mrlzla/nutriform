module
public import NutriForm.Validation.LesionTransitions
public import Mathlib.Analysis.SpecialFunctions.Log.Basic
import NutriForm.Validation.TurnoverProofs
import Mathlib.Tactic.Linarith

/-! Numerical bounds for the deployed inversion of the two-state OCT
    transition rates, conditional on the decoded probability inputs. -/
public section
namespace NutriForm.Validation.LesionTransitions
open Sensitivity (binary64)
open TurnoverUncertainty (decayBounds_sound)

noncomputable def exactRate (p q years : ℝ) : ℝ :=
  -(Real.log (1-(p+q))) * (p/(years*(p+q)))

private theorem guard_ok {p : Prop} [Decidable p] {x : Unit}
    (h : (guard p : Option Unit) = some x) : p := by
  by_cases ok : p
  · exact ok
  · simp [guard,ok] at h

def RateCertificate (onProb offProb years : Float) (r : Rates) : Prop :=
  ∃ a b t on off, binary64 onProb = some a ∧ binary64 offProb = some b ∧
    binary64 years = some t ∧ binary64 r.onRate = some on ∧ binary64 r.offRate = some off ∧
    0 ≤ a ∧ 0 ≤ b ∧ 0 < t ∧ a+b < 1 ∧ 0 ≤ on ∧ 0 ≤ off ∧
    |(on : ℝ) - exactRate a b t| ≤ (rateTolerance : ℝ) ∧
    |(off : ℝ) - exactRate b a t| ≤ (rateTolerance : ℝ)

theorem checkRates_sound {onProb offProb years proposal : Float} {r : Rates}
    (h : checkRates onProb offProb years proposal r = some ()) :
    RateCertificate onProb offProb years r := by
  simp only [checkRates, bind, Option.bind_eq_some_iff] at h
  obtain ⟨a,ha,b,hb,t,ht,p,_,on,hon,off,hoff,_,hguard,⟨lo,hi⟩,hd,hcheck⟩ := h
  have hn := guard_ok hguard
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hn
  obtain ⟨⟨⟨⟨⟨ha₀,hb₀⟩,ht₀⟩,hab⟩,hon₀⟩,hoff₀⟩ := hn
  let base : Rat := 1-(a+b)
  have hbase : 0 < (base : ℝ) := by
    exact_mod_cast sub_pos.mpr hab
  obtain ⟨_,hl,hh⟩ := decayBounds_sound hd hbase
  have hb' : (base : ℝ) = 1-((a : ℝ)+(b : ℝ)) := by simp [base]
  rw [hb'] at hl hh
  have eq := congrArg (fun x : ℝ => -(Real.log (1-x))) (add_comm (a:ℝ) (b:ℝ))
  have eq' := congrArg (fun x : ℝ => (t:ℝ)*x) (add_comm (a:ℝ) (b:ℝ))
  let onW : Rat := a/(t*(a+b))
  let offW : Rat := b/(t*(a+b))
  have denom : 0 ≤ t*(a+b) := mul_nonneg ht₀.le (add_nonneg ha₀ hb₀)
  have onW₀ : 0 ≤ (onW : ℝ) := by exact_mod_cast div_nonneg ha₀ denom
  have offW₀ : 0 ≤ (offW : ℝ) := by exact_mod_cast div_nonneg hb₀ denom
  have onEq : (onW : ℝ) = (a : ℝ)/((t : ℝ)*((a : ℝ)+(b : ℝ))) := by simp [onW]
  have offEq : (offW : ℝ) = (b : ℝ)/((t : ℝ)*((a : ℝ)+(b : ℝ))) := by simp [offW]
  have hcheck := guard_ok hcheck
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hcheck
  obtain ⟨⟨⟨h₁,h₂⟩,h₃⟩,h₄⟩ := hcheck
  have h₁' : (on : ℝ) - rateTolerance ≤ (lo : ℝ)*(onW : ℝ) := by exact_mod_cast h₁
  have h₂' : (hi : ℝ)*(onW : ℝ) ≤ (on : ℝ) + rateTolerance := by exact_mod_cast h₂
  have h₃' : (off : ℝ) - rateTolerance ≤ (lo : ℝ)*(offW : ℝ) := by exact_mod_cast h₃
  have h₄' : (hi : ℝ)*(offW : ℝ) ≤ (off : ℝ) + rateTolerance := by exact_mod_cast h₄
  refine ⟨a,b,t,on,off,ha,hb,ht,hon,hoff,ha₀,hb₀,ht₀,hab,hon₀,hoff₀,?_,?_⟩
  · have l := h₁'.trans (mul_le_mul_of_nonneg_right hl onW₀)
    have u := (mul_le_mul_of_nonneg_right hh onW₀).trans h₂'
    rw [onEq] at l u
    unfold exactRate
    exact abs_le.mpr ⟨by linarith, by linarith⟩
  · have l := h₃'.trans (mul_le_mul_of_nonneg_right hl offW₀)
    have u := (mul_le_mul_of_nonneg_right hh offW₀).trans h₄'
    rw [offEq, eq, eq'] at l u
    unfold exactRate
    exact abs_le.mpr ⟨by linarith, by linarith⟩

/-- A returned inversion has valid probabilities with a strictly positive
    second eigenvalue, a positive horizon, and both coefficient errors at
    most one hundred-millionth per year. -/
theorem identify_sound {onProb offProb years : Float} {r : Rates}
    (h : identify onProb offProb years = some r) :
    RateCertificate onProb offProb years r := by
  simp only [identify, bind, Option.bind_eq_some_iff] at h
  obtain ⟨_,_,h⟩ := h
  split at h
  · simp only [pure, Option.bind_some, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨u,hcheck,rfl⟩ := h
    cases u
    exact checkRates_sound hcheck
  · simp only [Option.bind_eq_some_iff, pure, Option.bind_some, Option.some.injEq] at h
    obtain ⟨_,_,u,hcheck,rfl⟩ := h
    cases u
    exact checkRates_sound hcheck

end NutriForm.Validation.LesionTransitions
