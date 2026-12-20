module
public import NutriForm.Validation.RegressionProofs
public import NutriForm.Validation.SequentialMediation

public section
namespace NutriForm.Validation.SequentialMediation

/-- Each certificate describes the exact binary64 array values used by this
    fit, including the actual column of realized mediator measurements. -/
def certified (x : Array (Array Float)) (y b : Array Float)
    (c : Regression.Certificate b.size) : Prop :=
  ∃ p, Regression.faithful x y b p ∧ Regression.accurate p.design p.response p.candidate c

def Evidence.valid {f : Fit} (cert : Evidence f) (rows : Panel) : Prop :=
  let x := rows.map fun r => design r.x r.active
  let full := rows.map fun r => (design r.x r.active).push r.m
  let y := rows.map Case.change
  certified x (rows.map Case.m) f.mediator cert.mediator ∧
  certified x y f.reduced cert.reduced ∧
  certified full y f.outcome cert.outcome

theorem checkFit_sound {rows f c} (h : checkFit rows f = some c) : c.valid rows := by
  simp only [checkFit,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,hm,_,hr,_,ho,rfl⟩ := h
  exact ⟨Regression.verify_sound hm, Regression.verify_sound hr, Regression.verify_sound ho⟩

/-- Successful sequential fits have certificates for all three regressions. -/
theorem fit_sound {rows f} (h : fit rows = some f) :
    candidate rows = some f ∧ ∃ c : Evidence f, c.valid rows := by
  simp only [fit,bind,Option.bind_eq_some_iff,pure,Option.some.injEq] at h
  obtain ⟨_,hf,c,checked,rfl⟩ := h
  exact ⟨hf,c,checkFit_sound checked⟩

/-- Joint fits and excluded-study early regressions use this entry point. -/
theorem ols_sound {xs y b} (h : ols xs y = some b) :
    NutriForm.Statistics.leastSquares xs y = some b ∧
    ∃ c : Regression.Certificate b.size, certified xs y b c := by
  simp only [ols,bind,Option.bind_eq_some_iff] at h
  obtain ⟨_,_,_,_,checked⟩ := h
  obtain ⟨qr,p,c,hp,ha⟩ := Regression.verifiedOLS_sound checked
  exact ⟨qr,c,p,hp,ha⟩

end NutriForm.Validation.SequentialMediation
