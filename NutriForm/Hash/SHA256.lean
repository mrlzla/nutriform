module
public import NutriForm.Hash.SHA256Spec

/-! SHA-256 on byte arrays, for hashing data files in linear time. The round constants
    and initial state come from the FIPS 180-4 specification in `SHA256Spec`, adapted from
    cslib-frontier. Tests.lean checks agreement with that specification on many lengths and
    with the NIST examples. -/
@[expose] public section
namespace NutriForm.Hash

def constants : Array UInt32 :=
  (SHA256Spec.sha256Constants.map fun w => w.toNat.toUInt32).toArray

def initialState : Array UInt32 :=
  (List.ofFn fun i => (SHA256Spec.sha256InitialState.get i).toNat.toUInt32).toArray

@[inline] def rotr (x n : UInt32) : UInt32 := (x >>> n) ||| (x <<< (32 - n))

/-- One compression step on the 64-byte block starting at `off` (FIPS 180-4, 6.2.2). -/
def compress (h : Array UInt32) (data : ByteArray) (off : Nat) : Array UInt32 := Id.run do
  let mut w : Array UInt32 := Array.mkEmpty 64
  for i in [:16] do
    let byte (j : Nat) : UInt32 := (data.get! (off + 4*i + j)).toUInt32
    w := w.push ((byte 0 <<< 24) ||| (byte 1 <<< 16) ||| (byte 2 <<< 8) ||| byte 3)
  for i in [16:64] do
    let x := w[i-15]!
    let y := w[i-2]!
    let s0 := rotr x 7 ^^^ rotr x 18 ^^^ (x >>> 3)
    let s1 := rotr y 17 ^^^ rotr y 19 ^^^ (y >>> 10)
    w := w.push (s1 + w[i-7]! + s0 + w[i-16]!)
  let mut a := h[0]!
  let mut b := h[1]!
  let mut c := h[2]!
  let mut d := h[3]!
  let mut e := h[4]!
  let mut f := h[5]!
  let mut g := h[6]!
  let mut k := h[7]!
  for i in [:64] do
    let t1 := k + (rotr e 6 ^^^ rotr e 11 ^^^ rotr e 25) + ((e &&& f) ^^^ ((~~~e) &&& g)) +
      constants[i]! + w[i]!
    let t2 := (rotr a 2 ^^^ rotr a 13 ^^^ rotr a 22) + ((a &&& b) ^^^ (a &&& c) ^^^ (b &&& c))
    k := g
    g := f
    f := e
    e := d + t1
    d := c
    c := b
    b := a
    a := t1 + t2
  return #[h[0]!+a, h[1]!+b, h[2]!+c, h[3]!+d, h[4]!+e, h[5]!+f, h[6]!+g, h[7]!+k]

/-- Append `0x80`, zero bytes and the 64-bit big-endian bit length (FIPS 180-4, 5.1.1). -/
def pad (data : ByteArray) : ByteArray := Id.run do
  let n := data.size
  let mut out := data.push 0x80
  for _ in [:(56 + 64 - (n + 1) % 64) % 64] do out := out.push 0
  for i in [:8] do out := out.push (8*n / 2^(8*(7-i)) % 256).toUInt8
  return out

def sha256 (data : ByteArray) : ByteArray := Id.run do
  let padded := pad data
  let mut h := initialState
  for block in [:padded.size/64] do h := compress h padded (64*block)
  let mut out := ByteArray.emptyWithCapacity 32
  for x in h do
    for shift in [24, 16, 8, 0] do out := out.push (x >>> shift.toUInt32).toUInt8
  return out

def hex (bytes : ByteArray) : String :=
  let digit (n : Nat) : Char := "0123456789abcdef".toList[n]!
  String.ofList (bytes.toList.flatMap fun b => [digit (b.toNat / 16), digit (b.toNat % 16)])

def hexDigest (data : ByteArray) : String := hex (sha256 data)

def fileDigest (path : System.FilePath) : IO String := return hexDigest (← IO.FS.readBinFile path)

end NutriForm.Hash
