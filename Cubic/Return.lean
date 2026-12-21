module

public import Cubic.Delay
public import Cubic.Results

@[expose] public section

/-! The 110 ms example with a threshold of 400 segments. -/
namespace Cubic

set_option maxRecDepth 100000
set_option maxHeartbeats 30000000

/-- Corollary 3.3 for single-segment ACKs and immediate responses. -/
theorem shortExact (n : Nat) :
    volumes shortRTT (6 + n * 45) = ⟨shortEntry, 630 + n * 13024, 150 + n * 3388⟩ := by
  have start : run shortRTT 6 (initial shortRTT) = ⟨shortEntry, 630, 150⟩ := by decide +kernel
  have cycle : run shortRTT 45 shortEntry = ⟨shortEntry, 13024, 3388⟩ := by decide +kernel
  unfold volumes
  rw [append, start]
  simp only [periodic shortRTT shortEntry 45 13024 3388 cycle n]

namespace Delay

theorem sumStep (n j : Nat) (s : Flow) :
    sumFlights (n + 1) j s = sumFlights n j s + atAge n j s := by
  induction n generalizing s j with
  | zero => simp [sumFlights, atAge]
  | succ n ih => rw [sumFlights, ih, sumFlights, atAge, Nat.add_assoc]

/-- The volume increment is the opening flight even at the response boundary. -/
theorem volumeStep (p d n : Nat) : volume p d (n + 1) = volume p d n + flight p d n := by
  unfold volume flight
  split
  · rw [Nat.min_eq_left (by omega), Nat.min_eq_left (by omega),
        Nat.sub_eq_zero_of_le (by omega), Nat.sub_eq_zero_of_le (by omega)]
    simp [sumFlights, Nat.succ_mul]
  · rw [Nat.min_eq_right (by omega), Nat.min_eq_right (by omega),
        show n + 1 - d = n - d + 1 by omega, sumStep, Nat.add_assoc]

private theorem shape (p l v d t : Nat) (h : check p l = (true, v)) (ht : t ≤ 46) :
    if d ≤ t ∧ t < d + l then flight p d t < p else flight p d t = p := by
  unfold flight
  by_cases early : t < d
  · simp [early, Nat.not_le_of_lt early]
  have test := scanSound p l 46 0 (restart { w := p })
    (congrArg Prod.fst h) (t - d) (by omega)
  simp only [Nat.zero_add] at test
  rw [ite_eq_right early]
  split <;> split at test <;> omega

/-- For a gap of 45 + a rounds, the previous trigger has cleared by the
second opening. At the next upcrossing both windows reach their peaks
and would remain there through a further round of waiting. -/
theorem crossing (a b : Nat) (ha : a ≤ 1) (hb : b ≤ 1) :
    (∀ t, 1 ≤ t → t < 44 + a → flight 320 a t + flight 80 b t < 400) ∧
    (∀ t, 44 + a ≤ t → t ≤ 45 + a → flight 320 a t = 320 ∧ flight 80 b t = 80) := by
  constructor
  · intro t ht lt
    have A := shape _ _ _ a t large (by omega)
    have B := shape _ _ _ b t small (by omega)
    split at A <;> split at B <;> omega
  · intro t ht le
    have A := shape _ _ _ a t large (by omega)
    have B := shape _ _ _ b t small (by omega)
    split at A <;> split at B <;> omega

/-- Direct sum of the flights between triggers, excluding the opening at the
first signal and including the opening at the next signal. -/
theorem interval (a b : Nat) (ha : a ≤ 1) (hb : b ≤ 1) :
    volume 320 a (45 + a) = 13024 + 320 * a ∧ volume 80 b (45 + a) = 3388 + 80 * a := by
  have A : sumFlights 45 0 (restart { w := 320 }) = 13024 := by decide +kernel
  have B : sumFlights 44 0 (restart { w := 80 }) = 3308 := by decide +kernel
  have C : sumFlights 45 0 (restart { w := 80 }) = 3388 := by decide +kernel
  have D : sumFlights 46 0 (restart { w := 80 }) = 3468 := by decide +kernel
  unfold volume
  rw [show 45 + a - a = 45 by omega, A]
  rcases (show 45 + a - b = 44 ∨ 45 + a - b = 45 ∨ 45 + a - b = 46 by omega)
    with e | e | e <;> rw [e] <;> omega

/-- Interval ratios remain within the same bounds under arbitrary concatenation. -/
theorem shares (a b : Nat → Nat) (ha : ∀ j, a j ≤ 1) (hb : ∀ j, b j ≤ 1) (k : Nat) :
    let z := aggregate a b k
    13024 * z.2 ≤ 3388 * z.1 ∧ 3468 * z.1 ≤ 13344 * z.2 := by
  have e : aggregate a b k = totals a k := by
    induction k with
    | zero => rfl
    | succ k ih =>
      obtain ⟨x, y⟩ := interval _ _ (ha k) (hb k)
      simp only [aggregate, totals, ih, x, y, Nat.add_assoc]
  rw [e]
  exact ratio a ha k

end Delay
end Cubic
