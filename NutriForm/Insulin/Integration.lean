module
public import NutriForm.Insulin.Adaptation
public import NutriForm.Insulin.Fructose
public import NutriForm.Insulin.Drinks

/-! Sugar delivery, substrate routing and exercise/sleep adaptation on a common
six-hour ledger. Food preparation determines the delivery coefficient upstream.
All transient pools are in kcal. A serving uses grams of available carbohydrate. -/
@[expose] public section
namespace NutriForm.Insulin.Integration

structure Model where
  tracer : Bool := true
  delayed : Bool := true
  adapt : Bool := true
  /-- Effective liver retention from otherwise unassigned captured carbon.
  This adjustable term is additional to the acute isotope lipid fraction. -/
  retention : Rat := 0
  deriving Repr, DecidableEq

def original : Model := ⟨false,false,false,0⟩
def tracerOnly : Model := ⟨true,false,false,0⟩
def withMatrix : Model := ⟨true,true,false,0⟩
def full : Model := {}

structure Food where
  name : String
  fructoseShare : Rat
  fastFraction : Rat
  deriving Repr, DecidableEq

structure Meal where
  food : Food
  grams : Rat
  deriving Repr, DecidableEq

structure Body where
  tissue : Dynamics.State := Dynamics.reference
  gutFructose : Rat := 0
  gutOther : Rat := 0
  lactate : Rat := 0
  delayedCarbon : Rat := 0
  deriving Repr, DecidableEq

def Body.total (b : Body) : Rat :=
  b.tissue.total + b.gutFructose + b.gutOther + b.lactate + b.delayedCarbon

def Body.valid (b : Body) (p : Dynamics.Settings) : Prop :=
  b.tissue.valid p ∧ 0 ≤ b.gutFructose ∧ 0 ≤ b.gutOther ∧ 0 ≤ b.lactate ∧ 0 ≤ b.delayedCarbon
instance (b : Body) (p : Dynamics.Settings) : Decidable (b.valid p) := by
  unfold Body.valid; infer_instance

structure Delivery where
  nowF : Rat
  nowG : Rat
  laterF : Rat
  laterG : Rat
  deriving Repr, DecidableEq

def deliver (m : Model) (b : Body) (a : Meal) : Delivery :=
  let fast := if m.delayed then a.food.fastFraction else 1
  let f := if m.tracer then 4 * a.grams * a.food.fructoseShare else 0
  let g := 4 * a.grams - f
  ⟨b.gutFructose + fast*f, b.gutOther + fast*g, (1-fast)*f, (1-fast)*g⟩

/-- Oxidize available lactate first. The unassigned remainder of the preceding
block enters the exchangeable carbohydrate pool once. -/
def adjusted (u : Dynamics.Input) (b : Body) (d : Delivery) (f : Fructose.Fate) :
    Dynamics.Input :=
  {u with carb := u.carb + d.nowG + b.delayedCarbon + 4*f.glucose
          demand := u.demand - min u.demand b.lactate}

def finish (p : Dynamics.Settings) (m : Model) (u : Dynamics.Input)
    (b : Body) (d : Delivery) (f : Fructose.Fate) (t : Dynamics.State) : Body :=
  let glyc := t.glycogen + 4*f.glycogen
  let excess := max 0 (glyc - p.glycogenCap)
  let retained := 4 * m.retention * f.unmodeledCaptured
  let lipid := {t.lipid with liver := t.lipid.liver + 4*f.lipid + retained + excess}
  {tissue := {t with lipid, glycogen := glyc - excess}
   gutFructose := d.laterF
   gutOther := d.laterG
   lactate := b.lactate - min u.demand b.lactate + 4*f.lactate
   delayedCarbon := 4*f.other - retained}

def step (p : Dynamics.Settings) (m : Model) (u : Dynamics.Input) (b : Body) (a : Meal) :
    Option Body := do
  guard (b.valid p ∧ u.valid ∧ 0 ≤ m.retention ∧ m.retention ≤ 1 ∧ 0 ≤ a.grams ∧
    0 ≤ a.food.fastFraction ∧ a.food.fastFraction ≤ 1 ∧
    0 ≤ a.food.fructoseShare ∧ a.food.fructoseShare ≤ 1)
  let d := deliver m b a
  let f ← Fructose.route (d.nowF/4)
  let t ← Dynamics.step p b.tissue (adjusted u b d f)
  let out := finish p m u b d f t.state
  guard (out.valid p)
  return out

structure State where
  body : Body := {}
  memory : Adaptation.Memory := {}
  deriving Repr, DecidableEq

def initial : State := {}

def quiet : Context.Session := ⟨.sitting,0,70,17/2,1/2⟩

structure Day where
  food : Food
  grams : Rat
  servings : Nat := 3
  mode : Drinks.Mode := .add
  session : Context.Session := quiet
  /-- Grams excluded upstream from exchangeable carbohydrate. Replacement
  still displaces the full ingested dose. Colonic salvage is outside this ledger. -/
  unabsorbed : Rat := 0
  /-- Signed fraction of added drink energy displaced from background
  carbohydrate. Replacement already displaces the full ingested dose. -/
  compensation : Rat := 0
  deriving Repr, DecidableEq

def Day.displaced (x : Day) : Rat :=
  if x.mode = .replace then x.grams else x.compensation * x.grams

def Day.net (x : Day) : Rat :=
  4*(x.grams - x.displaced - x.unabsorbed) - x.session.cost

def Day.background (x : Day) : Dynamics.Input :=
  {Dynamics.maintenance with carb := 250 - x.displaced}

/-- Three or four end-of-block servings. On three-serving days the last
block has no new dose and processes any remaining gut and lactate pools. -/
def day (m : Model) (s : State) (x : Day) : Option State := do
  guard ((x.servings = 3 ∨ x.servings = 4) ∧ 0 ≤ x.unabsorbed ∧
    x.unabsorbed ≤ x.grams ∧ x.background.valid ∧ (x.mode = .add ∨ x.compensation = 0))
  let mem ← Adaptation.roll s.memory ⟨x.session,x.net⟩
  let morning := Adaptation.overnight s.memory x.session.sleepHours
  let base := if m.adapt then Adaptation.settings Dynamics.standard morning
              else Adaptation.oldSettings Dynamics.standard x.session.sleepHours
  let moving := {base with contraction := x.session.fuelShare * x.session.cost}
  let a : Meal := ⟨x.food,(x.grams - x.unabsorbed) / x.servings⟩
  let t ← step base m x.background s.body a
  let t ← step base m x.background t a
  let t ← step moving m (Context.activeInput x.background x.session) t a
  let t ← step base m x.background t (if x.servings = 4 then a else {a with grams := 0})
  return ⟨t, if m.adapt then mem else .rested⟩

def run (m : Model) (plan : List Day) : Option State := plan.foldlM (day m) initial

def clamp (s : State) : Flux :=
  let k := Feeding.tissueK s.body.tissue.lipid
  let adjustedK : K50 := ⟨k.hepatic / Adaptation.hepaticFactor s.memory,
    k.peripheral / Adaptation.peripheralFactor s.memory⟩
  response illustration.fluxScale adjustedK 40

end NutriForm.Insulin.Integration
