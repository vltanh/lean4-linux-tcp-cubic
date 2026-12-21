module

public import Cubic.Results

@[expose] public section

namespace Cubic

set_option maxRecDepth 100000
set_option maxHeartbeats 4000000

/-- A single traversal checks all nonempty prefixes, accumulating the volumes
of the current block. -/
def good (c : Config) : Nat → State → Nat → Nat → Bool
  | 0, _, _, _ => true
  | n + 1, s, x, y =>
    decide (7 * (y + s.b.w) < x + s.a.w) &&
      good c n (next c s) (x + s.a.w) (y + s.b.w)

theorem goodSound (c : Config) (n : Nat) (s : State) (x y : Nat)
    (h : good c n s x y = true) (m : Nat) (pos : 0 < m) (le : m ≤ n) :
    7 * (y + (run c m s).b) < x + (run c m s).a := by
  induction n generalizing s x y m with
  | zero => omega
  | succ n ih =>
    simp only [good, Bool.and_eq_true, decide_eq_true_eq] at h
    cases m with
    | zero => omega
    | succ m =>
      cases m with
      | zero => simpa [run] using h.1
      | succ k =>
        have a := ih _ _ _ h.2 (k + 1) (by omega) (by omega)
        simpa only [run, Nat.add_assoc] using a

theorem fromFirst (c : Config) (t x y : Nat) (ht : t > 0)
    (start : run c 5 (initial c) = ⟨entry, 310, 30⟩)
    (cycle : run c t entry = ⟨entry, x, y⟩) (gap : 7 * y < x)
    (h₀ : good c 5 (initial c) 0 0 = true) (h : good c t entry 0 0 = true)
    (m : Nat) (hm : 0 < m) : 7 * (volumes c m).b < (volumes c m).a := by
  by_cases short : m ≤ 5
  · simpa [volumes] using goodSound c 5 _ 0 0 h₀ m hm short
  let n := (m - 5) / t
  let r := (m - 5) % t
  have hr : r < t := Nat.mod_lt _ ht
  have H : m = 5 + (n * t + r) := by
    have hh : n * t + r = m - 5 := by dsimp [n, r]; rw [Nat.mul_comm, Nat.div_add_mod]
    omega
  have whole : 7 * (n * y) ≤ n * x := by
    rw [Nat.mul_left_comm]
    exact Nat.mul_le_mul_left _ (Nat.le_of_lt gap)
  have tail : 7 * (run c r entry).b ≤ (run c r entry).a := by
    by_cases z : r = 0
    · simp [z, run]
    have g := goodSound c t entry 0 0 h r (by omega) (by omega)
    omega
  unfold volumes
  rw [H, allRounds c entry t x y 310 30 start cycle]
  simp only
  omega

theorem burstEvery (m : Nat) (hm : 0 < m) :
    7 * (volumes burst m).b < (volumes burst m).a :=
  fromFirst burst 13 1865 247 (by decide) burstStart burstCycle (by decide)
    (by decide +kernel) (by decide +kernel) m hm

theorem pacedEvery (m : Nat) (hm : 0 < m) :
    7 * (volumes paced m).b < (volumes paced m).a :=
  fromFirst paced 14 2003 267 (by decide) pacedStart pacedCycle (by decide)
    (by decide +kernel) (by decide +kernel) m hm

end Cubic
