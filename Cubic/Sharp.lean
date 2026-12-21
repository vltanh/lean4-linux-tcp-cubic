module

public import Cubic.Results

@[expose] public section

namespace Cubic.Sharp
set_option maxRecDepth 100000
set_option maxHeartbeats 4000000

/-- Retain the startup margin when checking prefixes of later periods. -/
def test (c : Config) (x y : Nat) : Nat → State → Nat → Nat → Bool
  | 0, _, _, _ => true
  | n + 1, s, a, b =>
    decide (x * (b + s.b.w) < y * (a + s.a.w)) &&
      test c x y n (next c s) (a + s.a.w) (b + s.b.w)

theorem sound (c : Config) (x y n : Nat) (s : State) (a b : Nat)
    (h : test c x y n s a b = true) (m : Nat) (pos : 0 < m) (le : m ≤ n) :
    x * (b + (run c m s).b) < y * (a + (run c m s).a) := by
  induction n generalizing s a b m with
  | zero => omega
  | succ n ih =>
    simp only [test, Bool.and_eq_true, decide_eq_true_eq] at h
    cases m with
    | zero => omega
    | succ m =>
      cases m with
      | zero => simpa [run] using h.1
      | succ k =>
        have z := ih _ _ _ h.2 (k + 1) (by omega) (by omega)
        simpa only [run, Nat.add_assoc] using z

theorem iterateBound (c : Config) (t x y : Nat) (ht : 0 < t)
    (start : run c 5 (initial c) = ⟨entry, 310, 30⟩)
    (cycle : run c t entry = ⟨entry, x, y⟩)
    (h₀ : test c x y 5 (initial c) 0 0 = true)
    (h : test c x y t entry 310 30 = true)
    (m : Nat) (hm : 0 < m) : x * (volumes c m).b < y * (volumes c m).a := by
  have init := sound c x y 5 _ 0 0 h₀
  by_cases short : m ≤ 5
  · simpa [volumes] using init m hm short
  let n := (m - 5) / t
  let r := (m - 5) % t
  have hr : r < t := Nat.mod_lt _ ht
  have H : m = 5 + (n * t + r) := by
    have hh : n * t + r = m - 5 := by dsimp [n, r]; rw [Nat.mul_comm, Nat.div_add_mod]
    omega
  have tail : x * (30 + (run c r entry).b) < y * (310 + (run c r entry).a) := by
    by_cases z : r = 0
    · simpa [z, run] using (show x * 30 < y * 310 by
        have f := init 5 (by decide) (by decide)
        rw [start] at f
        simpa using f)
    exact sound _ _ _ _ _ _ _ h r (by omega) (by omega)
  unfold volumes
  rw [H, allRounds c entry t x y 310 30 start cycle]
  have e : x * (n * y) = y * (n * x) := by ac_rfl
  simp only [Nat.mul_add] at tail ⊢
  omega

theorem burstBound (m : Nat) (hm : 0 < m) :
    1865 * (volumes burst m).b < 247 * (volumes burst m).a :=
  iterateBound burst 13 1865 247 (by decide) burstStart burstCycle
    (by decide +kernel) (by decide +kernel) m hm

theorem pacedBound (m : Nat) (hm : 0 < m) :
    2003 * (volumes paced m).b < 267 * (volumes paced m).a :=
  iterateBound paced 14 2003 267 (by decide) pacedStart pacedCycle
    (by decide +kernel) (by decide +kernel) m hm

/-- Every strictly larger rational proposed lower bound fails at a finite
block endpoint, for arbitrary integer numerator u and denominator v. -/
theorem best (c : Config) (x y t : Nat)
    (h : ∀ n, volumes c (5 + n * t) = ⟨entry, 310 + n * x, 30 + n * y⟩)
    (u v : Nat) (higher : v * x < u * y) :
    ∃ m, 0 < m ∧ v * (volumes c m).a < u * (volumes c m).b := by
  let n := 310 * v + 1
  refine ⟨5 + n * t, by omega, ?_⟩
  rw [h]
  have e := Nat.mul_le_mul_left n (show v * x + 1 ≤ u * y from higher)
  rw [Nat.mul_add, Nat.mul_one, ← Nat.mul_left_comm v n x,
      ← Nat.mul_left_comm u n y] at e
  simp only [Nat.mul_add]
  rw [Nat.mul_comm v 310]
  omega

theorem pacedOptimal (u v : Nat) (h : v * 2003 < u * 267) :
    ∃ m, 0 < m ∧ v * (volumes paced m).a < u * (volumes paced m).b :=
  best paced 2003 267 14 pacedExact u v h

theorem burstOptimal (u v : Nat) (h : v * 1865 < u * 247) :
    ∃ m, 0 < m ∧ v * (volumes burst m).a < u * (volumes burst m).b :=
  best burst 1865 247 13 burstExact u v h
end Cubic.Sharp
