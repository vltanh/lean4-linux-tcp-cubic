module

public import Cubic.Model

@[expose] public section

/-! Single-flow return intervals and trigger accounting for delays of 0 or 1
round at 110 ms. Trigger scheduling is supplied by the plateau argument. -/
namespace Cubic.Delay
set_option maxRecDepth 100000
set_option maxHeartbeats 20000000

/-- Each row checks the opening flight at this age (growth rounds already
completed). The final age is included. -/
def row (p l j w : Nat) := decide (if j < l then w < p else w = p)

/-- Test the plateau and sum openings from age j through j + n inclusive. -/
def scan (p l : Nat) : Nat → Nat → Flow → Bool × Nat
  | 0, j, s => (row p l j s.w, s.w)
  | n + 1, j, s =>
    let r := scan p l n (j + 1) (step j s)
    (row p l j s.w && r.1, s.w + r.2)

/-- Scan from reduction through age 46. -/
def check (p l : Nat) := scan p l 46 0 (restart { w := p })

theorem large : check 320 44 = (true, 13664) := by decide +kernel

theorem small : check 80 23 = (true, 3548) := by decide +kernel

theorem scanSound (p l n j : Nat) (s : Flow) (h : (scan p l n j s).1 = true)
    (i : Nat) (le : i ≤ n) :
    if j + i < l then atAge i j s < p else atAge i j s = p := by
  induction n generalizing i j s with
  | zero =>
    have e : i = 0 := by omega
    simpa [scan, row, e, atAge] using h
  | succ n ih =>
    simp only [scan, Bool.and_eq_true] at h
    cases i with
    | zero => simpa [row, atAge] using h.1
    | succ i =>
      have a := ih _ _ h.2 i (by omega)
      have e : j + 1 + i = j + (i + 1) := by omega
      rw [e] at a
      exact a

/-- M is the maximum of the lag plus the first return age. -/
theorem timing (L H D M now next : Nat)
    (low : now + L ≤ M) (high : M + D ≤ H) (late : next ≤ D) :
    L ≤ M + next - now ∧ M + next - now ≤ H ∧ M + next - now + now = M + next := by omega

/-- Volume through age 46, minus a plateau suffix. -/
def common (p v M now next : Nat) :=
  (v - (46 - (M + next - now)) * p) + now * p - next * p

theorem trigger (a b a' b' : Nat) (ha : a ≤ 1) (hb : b ≤ 1)
    (ha' : a' ≤ 1) (hb' : b' ≤ 1) :
    let M := max (a + 44) (b + 23)
    44 ≤ M + a' - a ∧ M + a' - a ≤ 46 ∧ 23 ≤ M + b' - b ∧ M + b' - b ≤ 46 ∧
    common 320 (check 320 44).2 M a a' = 13024 + 320 * a ∧
    common 80 (check 80 23).2 M b b' = 3388 + 80 * a := by
  rw [large, small]
  simp only [common]
  omega

/-- Any sequence of trigger gaps of 45 or 46 rounds. -/
def totals (lag : Nat → Nat) : Nat → Nat × Nat
  | 0 => (0, 0)
  | k + 1 =>
    let z := totals lag k
    (z.1 + 13024 + 320 * lag k, z.2 + 3388 + 80 * lag k)

theorem ratio (lag : Nat → Nat) (h : ∀ j, lag j ≤ 1) (k : Nat) :
    13024 * (totals lag k).2 ≤ 3388 * (totals lag k).1 ∧
    3468 * (totals lag k).1 ≤ 13344 * (totals lag k).2 := by
  induction k with
  | zero => simp [totals]
  | succ k ih =>
    have e := h k
    simp only [totals]
    omega
end Cubic.Delay
