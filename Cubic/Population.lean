module

public import Cubic.Model

@[expose] public section

/-! Four arrival cohorts. Counts and the threshold at every round are arbitrary
subject to the bounds in Band. One ACK per segment on the 272 ms clock. -/
namespace Cubic.Population
set_option maxRecDepth 100000
set_option maxHeartbeats 5000000

/-- A window vector at most low lies below every threshold in the band. -/
def small (v : Four) : Prop := v.a ≤ 159 ∧ v.b ≤ 80 ∧ v.c ≤ 40 ∧ v.d ≤ 20
instance (v : Four) : Decidable (small v) := by unfold small; infer_instance

def check : Nat → World → World × Four × Bool
  | 0, s => (s, ⟨0, 0, 0, 0⟩, true)
  | n + 1, s =>
    let hit := decide (windows s = top)
    let z := check n (update s hit)
    (z.1, add (windows s) z.2.1, (hit || decide (small (windows s))) && z.2.2)

theorem sound (m : Four) (link : Nat → Nat) (h : Band m link)
    (n i : Nat) (s : World) (ok : (check n s).2.2 = true) :
    exec m link n i s = ((check n s).1, (check n s).2.1) := by
  induction n generalizing i s with
  | zero => rfl
  | succ n ih =>
    simp only [check, Bool.and_eq_true] at ok
    have same : marked m link i s = decide (windows s = top) := by
      have ⟨hl, hh⟩ := h i
      by_cases e : windows s = top
      · simp [marked, e, hh]
      · have v := ok.1
        simp [e, small] at v
        obtain ⟨A, B, C, D⟩ := v
        have less : dot m (windows s) ≤ dot m low :=
          Nat.add_le_add (Nat.add_le_add (Nat.add_le_add
            (Nat.mul_le_mul_left m.a A) (Nat.mul_le_mul_left m.b B))
            (Nat.mul_le_mul_left m.c C)) (Nat.mul_le_mul_left m.d D)
        have no := Nat.not_le_of_lt (Nat.lt_of_le_of_lt less hl)
        simp [marked, e, no]
    simp only [exec, same, ih (i + 1) _ ok.2, check]

/-- Per-member volumes through the first mark. -/
def introVol : Four := ⟨310, 150, 70, 30⟩

/-- Per-member volumes between successive marks. -/
def blockVol : Four := ⟨2003, 1025, 523, 267⟩

theorem introCheck : check 5 first = (steady, introVol, true) := by decide +kernel

theorem blockCheck : check 14 steady = (steady, blockVol, true) := by decide +kernel

theorem compose (m : Four) (l : Nat → Nat) (n r i : Nat) (s : World) :
    exec m l (n + r) i s =
    let x := exec m l n i s
    let y := exec m l r (i + n) x.1
    (y.1, add x.2 y.2) := by
  induction n generalizing i s with
  | zero => simp [exec, add]
  | succ n ih =>
    have eq : i + (n + 1) = i + 1 + n := by omega
    simp only [Nat.succ_add, exec, ih, eq, add, Nat.add_assoc]

theorem blocks (m : Four) (l : Nat → Nat) (h : Band m l) (k i : Nat) :
    exec m l (k * 14) i steady = (steady, mul k blockVol) := by
  induction k with
  | zero => simp [exec, mul]
  | succ k ih =>
    have step := sound m l h 14 (i + k * 14) steady (by rw [blockCheck])
    rw [blockCheck] at step
    rw [Nat.succ_mul, compose, ih]
    simp [step, add, mul, Nat.succ_mul]

/-- Total volume per member of each cohort, from the empty history up to
the (k+1)-st marking round, for arbitrary multiplicities and signal thresholds. -/
theorem repeated (m : Four) (l : Nat → Nat) (h : Band m l) (k : Nat) :
    exec m l (5 + k * 14) 0 first = (steady, add introVol (mul k blockVol)) := by
  have init := sound m l h 5 0 first (by rw [introCheck])
  rw [introCheck] at init
  rw [compose, init]
  simp [blocks m l h]

theorem bandNonempty (m : Four) (ha : 0 < m.a) : Band m (fun _ => dot m top) := by
  intro j
  simp [dot, low, top]
  omega

end Cubic.Population
