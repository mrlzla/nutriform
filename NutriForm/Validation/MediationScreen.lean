module
public import NutriForm.Validation.SequentialMediation
public import NutriForm.Validation.StudentTail

/-! Retrospective multiplicity screen over every registered single-marker path.
    Each path's joint-significance p-value is the larger of two coefficient
    p-values: assignment in the mediator regression and the mediator in the
    outcome regression. The family is then adjusted by Benjamini–Hochberg and
    Benjamini–Yekutieli. The adjustment is exact on the binary64 p-values.
    A small adjusted p-value cannot establish a causal pathway. -/
@[expose] public section
namespace NutriForm.Validation.MediationScreen
open SequentialMediation
open NutriForm.Statistics (Vector)

def pi : Float := 3.141592653589793

/-- Two-sided Student t tail `P(|T| ≥ t)` for an integer number of degrees of
    freedom, from the finite series in Abramowitz and Stegun 26.7.3–4. Below
    0.05 the complementary tail of the same series avoids cancellation. -/
def studentTail (t : Float) (df : Nat) : Option Float := do
  guard (df > 0 && t.isFinite)
  let a := t.abs
  if a == 0 then return 1
  let v := df.toFloat
  let h := (v + a*a).sqrt
  let s := a / h
  let c := v.sqrt / h
  let c2 := v / (v + a*a)
  let odd := df % 2 == 1
  let ratio (k : Nat) : Float :=
    if odd then (2*k+2).toFloat / (2*k+3).toFloat else (2*k+1).toFloat / (2*k+2).toFloat
  let mut coef : Float := 1
  let mut power : Float := 1
  let mut head : Float := 0
  for k in [:df/2] do
    head := head + coef*power
    coef := coef * ratio k
    power := power * c2
  let near := if odd then 2/pi * (Float.atan (v.sqrt/a) - s*c*head) else 1 - s*head
  if near ≥ 0.05 then return min 1 near
  -- The full series sums to one, so the omitted terms give the tail directly.
  let mut tail : Float := 0
  let mut k := df/2
  let mut done := false
  for _ in [:2000000] do
    let term := coef*power
    tail := tail + term
    if term ≤ 1e-17 * tail * (1 - c2) then
      done := true
      break
    coef := coef * ratio k
    power := power * c2
    k := k+1
  guard done
  let p := if odd then 2/pi*s*c*tail else s*tail
  guard (p.isFinite && 0 ≤ p && p ≤ 1)
  return p

structure Component where
  estimate : Float
  p : Float
  robust : Float
  df : Nat
  tStat : Float
  tRobust : Float
  deriving Inhabited

/-- Ordinary and HC3 t tests for coefficient `j` of a full-rank least-squares fit.
    Both use `n - k` degrees of freedom. -/
def component (xs : Array Vector) (y : Vector) (j : Nat) : Option Component := do
  let f ← NutriForm.Statistics.factor xs
  let k := f.q.size
  let n := y.size
  guard (xs.size == n && n > k && j < k && y.all Float.isFinite)
  let b := f.solve y
  let e := (xs.zip y).map fun (x, v) => v - dot x b
  -- Row j of the pseudoinverse S⁻¹R⁻¹Qᵀ. Solve Rᵀ w = e_j, then combine Q.
  let mut w : Vector := Array.replicate k 0
  for l in [:k] do
    let mut v : Float := if l == j then 1 else 0
    for i in [:l] do v := v - f.r[l]![i]! * w[i]!
    w := w.set! l (v / f.r[l]![l]!)
  let row : Vector := (Array.range n).map fun i =>
    ((List.range k).foldl (fun (acc : Float) l => acc + w[l]! * f.q[l]![i]!) 0) / f.scales[j]!
  let leverage : Vector := (Array.range n).map fun i => (f.q.map fun col => col[i]! * col[i]!).sum
  guard (leverage.all (· < 1 - 1e-12))
  let se := (dot row row).sqrt * (dot e e).sqrt / (n-k).toFloat.sqrt
  let terms : Vector := (Array.range n).map fun i =>
    let z : Float := row[i]! * e[i]! / ((1 : Float) - leverage[i]!)
    z*z
  let hc3 := terms.sum.sqrt
  guard (se.isFinite && se > 0 && hc3.isFinite && hc3 > 0)
  let t := b[j]!.abs
  let (z, zr) := (t/se, t/hc3)
  return ⟨b[j]!, ← studentTail z (n-k), ← studentTail zr (n-k), n-k, z, zr⟩

/-- Certified distances of the ordinary and HC3 p-values from the closed-form tail. -/
def Component.certify (c : Component) : Option (Rat × Rat) := do
  return (← StudentTail.certify c.df c.tStat c.p, ← StudentTail.certify c.df c.tRobust c.robust)

/-- Family members at or below `q`. Tied values share the largest rank. -/
def rank (ps : List Rat) (q : Rat) : Nat := ps.countP fun x => decide (x ≤ q)

/-- Step-up bound `m c q / rank q` for a family member `q`. -/
def bound (ps : List Rat) (c q : Rat) : Rat := ps.length * c * q / rank ps q

/-- Smallest bound among members at or above `p`, capped at one. `c = 1` gives
    Benjamini–Hochberg and `c = Σ 1/i` gives Benjamini–Yekutieli. -/
def adjusted (ps : List Rat) (c p : Rat) : Rat :=
  (ps.filter fun q => decide (p ≤ q)).foldl (fun a q => min a (bound ps c q)) 1

def harmonic (m : Nat) : Rat := ((List.range m).map fun (i : Nat) => (1 : Rat) / ((i + 1 : Nat) : Rat)).sum

def ratToFloat (q : Rat) : Float := Float.ofInt q.num / q.den.toFloat

/-- Adjust the decoded family exactly, then round each result to binary64. -/
def adjust (ps : Array Float) (c : Rat) : Option (Array Float) := do
  let qs ← ps.toList.mapM Sensitivity.binary64
  guard (qs.all fun q => 0 ≤ q && q ≤ 1)
  return (qs.map fun q => ratToFloat (adjusted qs c q)).toArray

def pow10 (e : Int) : Rat :=
  if e ≥ 0 then ((10 ^ e.toNat : Nat) : Rat) else 1 / ((10 ^ (-e).toNat : Nat) : Rat)

def halfEven (r : Rat) : Nat :=
  let f := r.floor
  let rest := r - f
  (if rest > 1/2 || (rest == 1/2 && f % 2 == 1) then f + 1 else f).toNat

def trimZeros (cs : List Char) : List Char :=
  (cs.reverse.dropWhile (· == '0')).reverse

/-- Python's `%.12g` for the exact binary64 value, rounding half to even. -/
def formatG (x : Float) (digits : Nat := 12) : Option String := do
  guard (digits > 0)
  let q ← Sensitivity.binary64 x
  if q == 0 then return "0"
  let sign := if q < 0 then "-" else ""
  let a := if q < 0 then -q else q
  let mut e : Int := 0
  for _ in [:700] do
    if a < pow10 e then e := e - 1
    else if pow10 (e+1) ≤ a then e := e + 1
  guard (pow10 e ≤ a && a < pow10 (e+1))
  let mut n := halfEven (a * pow10 ((digits : Int) - 1 - e))
  if n == 10 ^ digits then
    n := n / 10
    e := e + 1
  let ds := (toString n).toList
  guard (ds.length == digits)
  if -4 ≤ e && e < digits then
    let (whole, frac) :=
      if e ≥ 0 then (ds.take (e.toNat+1), ds.drop (e.toNat+1))
      else (['0'], List.replicate ((-e).toNat - 1) '0' ++ ds)
    let frac := trimZeros frac
    return sign ++ String.ofList whole ++ (if frac.isEmpty then "" else "." ++ String.ofList frac)
  let frac := trimZeros ds.tail
  let size := toString e.natAbs
  let exponent := (if e < 0 then "e-" else "e+") ++ (if size.length < 2 then "0" else "") ++ size
  return sign ++ String.ofList (ds.take 1) ++
    (if frac.isEmpty then "" else "." ++ String.ofList frac) ++ exponent

/-- Registered paths in file order, which fixes the row order of the table. -/
def schedule : Option (List Path) := do
  let text := include_str "../../data/curated/studies/mediation-paths.tsv"
  let _ :: rows := text.trimAscii.toString.splitOn "\n" | none
  rows.mapM fun row => do
    let [s,c,m,y,k,o,_] := row.splitOn "\t" | none
    return Path.mk s c (← m.toNat?) (← y.toNat?) k o

structure Screened where
  key : Path
  n : Nat
  roster : Nat
  noOverlap : Bool
  tips : Bool
  timing : Bool
  a : Component
  b : Component
  deriving Inhabited

def Screened.joint (s : Screened) : Float := max s.a.p s.b.p
def Screened.robust (s : Screened) : Float := max s.a.robust s.b.robust

def agrees (x y : Float) : Bool := (x - y).abs ≤ 1e-9 * (1 + y.abs)

/-- Test the two coefficients of the certified fit on its complete cases. -/
def screen (g : Group) : Except String Screened := do
  let some f := fit g.rows
    | throw s!"{g.key.label}: regression or coefficient certification failed"
  let xs := g.rows.map fun r => design r.x r.active
  let ms := g.rows.map Case.m
  let some a := component xs ms 1
    | throw s!"{g.key.label}: assignment test in the mediator regression failed"
  let full := (xs.zip ms).map fun (x, m) => x.push m
  let some b := component full (g.rows.map Case.change) (xs[0]!.size)
    | throw s!"{g.key.label}: mediator test in the outcome regression failed"
  unless agrees a.estimate f.a && agrees b.estimate f.beta do
    throw s!"{g.key.label}: tested coefficients differ from the certified fit"
  unless a.certify.isSome && b.certify.isSome do
    throw s!"{g.key.label}: a p-value is not within {StudentTail.tolerance} of the closed-form t tail"
  let (some beta, some ratio) := (Sensitivity.binary64 f.beta, Sensitivity.binary64 f.residualRatio)
    | throw s!"{g.key.label}: nonfinite fitted slope"
  let act := (g.rows.filter (·.active)).map Case.m
  let ref := (g.rows.filter (!·.active)).map Case.m
  let (some amin, some amax, some rmin, some rmax) := (act.min?, act.max?, ref.min?, ref.max?)
    | throw s!"{g.key.label}: missing comparison arm"
  -- |β| / √(β² + r²) < 0.30 exactly when 91 β² < 9 r².
  return ⟨g.key, g.rows.size, g.roster, max amin rmin > min amax rmax,
    91*beta*beta < 9*ratio*ratio,
    g.key.study == "Bath" && g.key.marker.startsWith "cgm_", a, b⟩

def header := "study,contrast,day_m,day_y,mediator,outcome,n,roster,no_overlap,tips_below_030,timing_flag,df_a,df_b,p_a,p_b,p_joint,hc3_p_a,hc3_p_b,hc3_p_joint,by_adjusted,bh_adjusted,hc3_by_adjusted,hc3_bh_adjusted"

def table (groups : Array Group) : Except String (Array String) := do
  let some order := schedule | throw "Invalid compiled mediation study schedule"
  let byKey : Std.HashMap Path Group := groups.foldl (fun t g => t.insert g.key g) {}
  unless byKey.size == groups.size && order.length == groups.size && order.all byKey.contains do
    throw "The panel and the registry define different path families"
  let rows ← order.toArray.mapM fun k => screen byKey[k]!
  let m := rows.size
  let some [byJ, bhJ, byR, bhR] :=
      [(rows.map (·.joint), harmonic m), (rows.map (·.joint), 1),
       (rows.map (·.robust), harmonic m), (rows.map (·.robust), 1)].mapM fun (ps, c) => adjust ps c
    | throw "A p-value is outside [0, 1]"
  let flag (b : Bool) := if b then "1" else "0"
  let mut lines := #[header]
  for i in [:m] do
    let s := rows[i]!
    let some values := [s.a.p, s.b.p, s.joint, s.a.robust, s.b.robust, s.robust,
        byJ[i]!, bhJ[i]!, byR[i]!, bhR[i]!].mapM (formatG ·)
      | throw s!"{s.key.label}: nonfinite p-value"
    lines := lines.push (String.intercalate "," ([s.key.label, toString s.n, toString s.roster,
      flag s.noOverlap, flag s.tips, flag s.timing, toString s.a.df, toString s.b.df] ++ values))
  return lines

def boundsHeader := "study,contrast,day_m,day_y,mediator,outcome,equation,test,df,t_bits,p_bits,error_1e18"

/-- Each published p-value with its certified distance from the closed-form tail,
    rounded up to units of 10⁻¹⁸. -/
def bounds (groups : Array Group) : Except String (Array String) := do
  let some order := schedule | throw "Invalid compiled mediation study schedule"
  let byKey : Std.HashMap Path Group := groups.foldl (fun t g => t.insert g.key g) {}
  unless order.all byKey.contains do throw "The panel and the registry define different path families"
  let mut lines := #[boundsHeader]
  for k in order do
    let s ← screen byKey[k]!
    for (name, c) in [("mediator", s.a), ("outcome", s.b)] do
      let some (e, r) := c.certify | throw s!"{k.label}: certification failed"
      for (test, t, p, err) in [("ols", c.tStat, c.p, e), ("hc3", c.tRobust, c.robust, r)] do
        lines := lines.push s!"{k.label},{name},{test},{c.df},{t.toBits},{p.toBits},{(err * 1000000000000000000).ceil}"
  return lines

def runBounds : IO UInt32 := do
  let some groups ← load | return 2
  match bounds groups with
  | .error msg => IO.eprintln msg; return 1
  | .ok lines =>
    for line in lines do IO.println line
    return 0

def run : IO UInt32 := do
  let some groups ← load | return 2
  match table groups with
  | .error msg => IO.eprintln msg; return 1
  | .ok lines =>
    for line in lines do IO.println line
    return 0

private def near (x y : Float) (tol : Float) : Bool := (x - y).abs ≤ tol * y.abs

#guard (studentTail 1 1).any (near · 0.5 1e-15)
#guard (studentTail 1 2).any (near · (1 - 1/(3 : Float).sqrt) 1e-15)
#guard (studentTail 3 3).any (near · (2/pi*(Float.atan ((3 : Float).sqrt/3) - 3*(3 : Float).sqrt/12)) 1e-13)
#guard (studentTail 100 2).any (near · (1 - 100/(10002 : Float).sqrt) 1e-11)
#guard (studentTail 10 3).any (near · (2/pi*(Float.atan ((3 : Float).sqrt/10) - 10*(3 : Float).sqrt/103)) 1e-12)
#guard studentTail 0 5 == some 1
#guard studentTail 1 0 == none

#guard let ps : List Rat := [1/100, 4/100, 3/100, 5/1000]
  ps.map (adjusted ps 1) == [1/50, 1/25, 1/25, 1/50]
#guard let ps : List Rat := [2/100, 2/100]
  ps.map (adjusted ps 1) == [1/50, 1/50]
#guard harmonic 3 = 11/6

end NutriForm.Validation.MediationScreen
