/-
Copyright (c) 2026 Samuel Schlesinger. All rights reserved.
Released under Apache 2.0 license as described in the file LICENSE.
Authors: Samuel Schlesinger

Adapted for NutriForm from cslib-frontier,
`CslibFrontier/Crypto/Primitives/Hash/SHA2.lean` at revision 3fe6105eaa.
Changes: SHA-512 removed, the namespace renamed, `ℕ` written as `Nat`, and the
`ByteString` dependency replaced by the minimal definitions below.
-/

module

/-!
# SHA-256 specification

The byte-aligned SHA-256 hash function from NIST FIPS 180-4, as an executable
specification on lists of bytes. Words are `BitVec 32`, so addition and logical operations
have the modular semantics of Sections 4 and 6. Padding follows Section 5.1.1.

Indexing the padded list costs time linear in its length, so hashing a long input takes
quadratic time. `NutriForm.Hash.sha256` is the byte-array implementation used for files.
Tests.lean checks that the two agree.
-/

public section

namespace NutriForm.Hash.SHA256Spec

/-- A byte, as in cslib-frontier's `ByteString`. -/
abbrev Byte := Fin (2 ^ 8)

/-- A byte string whose length is part of its type. -/
abbrev FixedBytes (n : Nat) := Fin n → Byte

namespace FixedBytes

/-- The list view of a fixed-length byte string. -/
@[expose] def toList {n : Nat} (X : FixedBytes n) : List Byte := List.ofFn X

@[simp] theorem length_toList {n : Nat} (X : FixedBytes n) : X.toList.length = n := by
  simp [toList]

end FixedBytes

/-- The `n` big-endian bytes of `value`, reduced modulo `2^(8n)`. -/
def natToFixedBytesBE (n value : Nat) : FixedBytes n := fun i =>
  ⟨value / 2 ^ (8 * (n - 1 - i.val)) % 256, Nat.mod_lt _ (by decide)⟩

/-- A SHA-256 word. -/
abbrev Word32 := BitVec 32

/-- The eight-word SHA-256 chaining state. -/
abbrev SHA256State := Vector Word32 8

/-- The FIPS 180-4 SHA-256 domain for a byte-aligned message: its bit length is below `2^64`. -/
@[expose] def ValidSHA256Input (input : List Byte) : Prop := input.length < 2 ^ 61

instance (input : List Byte) : Decidable (ValidSHA256Input input) := by
  unfold ValidSHA256Input
  infer_instance

/-- The 64 SHA-256 round constants from FIPS 180-4, Section 4.2.2. -/
def sha256Constants : List Word32 :=
  [0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
    0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]

/-- The SHA-256 initial hash value from FIPS 180-4, Section 5.3.3. -/
def sha256InitialState : SHA256State := Vector.ofFn fun i =>
  [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19].getD i.val 0

/-- FIPS 180-4 choice function. -/
private def choose {w : Nat} (x y z : BitVec w) : BitVec w :=
  (x &&& y) ^^^ ((~~~ x) &&& z)

/-- FIPS 180-4 majority function. -/
private def majority {w : Nat} (x y z : BitVec w) : BitVec w :=
  (x &&& y) ^^^ (x &&& z) ^^^ (y &&& z)

private def bigSigma2560 (x : Word32) : Word32 :=
  x.rotateRight 2 ^^^ x.rotateRight 13 ^^^ x.rotateRight 22

private def bigSigma2561 (x : Word32) : Word32 :=
  x.rotateRight 6 ^^^ x.rotateRight 11 ^^^ x.rotateRight 25

private def smallSigma2560 (x : Word32) : Word32 :=
  x.rotateRight 7 ^^^ x.rotateRight 18 ^^^ (x >>> 3)

private def smallSigma2561 (x : Word32) : Word32 :=
  x.rotateRight 17 ^^^ x.rotateRight 19 ^^^ (x >>> 10)

/-- Pack four bytes as one big-endian SHA-256 word. -/
private def word32OfBytes (block : FixedBytes 64) (i : Fin 16) : Word32 :=
  BitVec.ofNat 32
    (block ⟨4 * i, by omega⟩ * 2 ^ 24 +
      block ⟨4 * i + 1, by omega⟩ * 2 ^ 16 +
      block ⟨4 * i + 2, by omega⟩ * 2 ^ 8 +
      block ⟨4 * i + 3, by omega⟩)

private def sha256Schedule (block : FixedBytes 64) : List Word32 :=
  (List.range 48).foldl (fun words _ =>
    let t := words.length
    words ++ [smallSigma2561 (words.getD (t - 2) 0) + words.getD (t - 7) 0 +
      smallSigma2560 (words.getD (t - 15) 0) + words.getD (t - 16) 0])
    (List.ofFn (word32OfBytes block))

private def sha256Round (state : SHA256State) (roundData : Word32 × Word32) : SHA256State :=
  let t1 := state.get 7 + bigSigma2561 (state.get 4) +
    choose (state.get 4) (state.get 5) (state.get 6) + roundData.1 + roundData.2
  let t2 := bigSigma2560 (state.get 0) +
    majority (state.get 0) (state.get 1) (state.get 2)
  Vector.ofFn fun i =>
    [t1 + t2, state.get 0, state.get 1, state.get 2,
      state.get 3 + t1, state.get 4, state.get 5, state.get 6].getD i.val 0

/-- One SHA-256 compression step on an exact 64-byte block (FIPS 180-4, Section 6.2.2). -/
def sha256Compress (state : SHA256State) (block : FixedBytes 64) : SHA256State :=
  let working := (sha256Constants.zip (sha256Schedule block)).foldl sha256Round state
  Vector.ofFn fun i => state.get i + working.get i

/-- Byte-aligned SHA-256 padding from FIPS 180-4, Section 5.1.1. -/
def sha256Pad (input : List Byte) : List Byte :=
  let zeroBytes := (56 + 64 - (input.length + 1) % 64) % 64
  input ++ [0x80] ++ List.replicate zeroBytes 0 ++
    (natToFixedBytesBE 8 (8 * input.length)).toList

/-- SHA-256 padding produces a whole number of 64-byte blocks. -/
@[simp] theorem sha256Pad_length_mod (input : List Byte) :
    (sha256Pad input).length % 64 = 0 := by
  simp only [sha256Pad, List.length_append, List.length_cons, List.length_nil,
    List.length_replicate, FixedBytes.length_toList]
  omega

private def blockFromList (blockBytes : Nat) (input : List Byte) (block : Nat) :
    FixedBytes blockBytes := fun i => input.getD (block * blockBytes + i.val) 0

private def sha256State (input : List Byte) : SHA256State :=
  let padded := sha256Pad input
  (List.range (padded.length / 64)).foldl
    (fun state block => sha256Compress state (blockFromList 64 padded block)) sha256InitialState

private def sha256StateBytes (state : SHA256State) : FixedBytes 32 := fun i =>
  ⟨(state.get ⟨i.val / 4, by omega⟩).toNat / 2 ^ (8 * (3 - i.val % 4)) % 256,
    Nat.mod_lt _ (by decide)⟩

/-- SHA-256 digest computation on a byte-aligned message. `ValidSHA256Input` records the standard
input domain separately. -/
def sha256 (input : List Byte) : FixedBytes 32 :=
  sha256StateBytes (sha256State input)

/-- The 32 bytes of the SHA-256 digest as a list. Execution computes the hash state once. -/
def sha256Bytes (input : List Byte) : List Byte :=
  (sha256StateBytes (sha256State input)).toList

/-- `sha256Bytes` lists the bytes of `sha256`. -/
theorem sha256Bytes_eq_toList (input : List Byte) : sha256Bytes input = (sha256 input).toList :=
  (rfl)

end NutriForm.Hash.SHA256Spec
