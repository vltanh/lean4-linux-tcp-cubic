import Cubic.Model
namespace Cubic

set_option maxRecDepth 100000
set_option maxHeartbeats 4000000

def burst : Config := ⟨300,180,3,1,false⟩
def paced : Config := ⟨272,180,3,1,true⟩
def entry : State := ⟨.growth 0, restart {w := 160}, restart {w := 20}⟩

theorem burstStart : run burst 5 (initial burst) = ⟨entry,310,30⟩ := by decide +kernel
theorem burstCycle : run burst 13 entry = ⟨entry,1865,247⟩ := by decide +kernel
theorem pacedCycle : run paced 14 entry = ⟨entry,2003,267⟩ := by decide +kernel

end Cubic

namespace Cubic

theorem pacedStart : run paced 5 (initial paced) = ⟨entry,310,30⟩ := by decide +kernel

/-- A finite return to the controller state certifies every future block.
No induction hypothesis about the link or future losses is required. -/
theorem periodic (c : Config) (s : State) (t x y : Nat)
    (h : run c t s = ⟨s,x,y⟩) (n : Nat) :
    run c (n*t) s = ⟨s,n*x,n*y⟩ := by
  induction n with
  | zero => simp [run]
  | succ n ih => rw [Nat.succ_mul, append, ih]; simp [h, Nat.succ_mul]

theorem allRounds (c : Config) (s : State) (t x y u v : Nat)
    (start : run c 5 (initial c) = ⟨s,u,v⟩)
    (cycle : run c t s = ⟨s,x,y⟩) (n r : Nat) :
    run c (5 + (n*t+r)) (initial c) =
    ⟨(run c r s).state,u+(n*x+(run c r s).a),v+(n*y+(run c r s).b)⟩ := by
  rw [append,start]
  simp only [append c (n*t) r, periodic c s t x y cycle n]

theorem prefixBound (c : Config) (s : State) (t x y r : Nat)
    (h : run c t s = ⟨s,x,y⟩) (hr : r ≤ t) :
    (run c r s).a ≤ x ∧ (run c r s).b ≤ y := by
  have H := append c r (t-r) s
  rw [Nat.add_sub_of_le hr, h] at H
  simp only [Trace.mk.injEq] at H
  omega

def volumes (c : Config) (n : Nat) := run c n (initial c)

/-- All prefixes, including incomplete cycles, have bounded discrepancy
from the stated rational rates. -/
theorem rates (c : Config) (s : State) (t x y : Nat) (ht : 0 < t)
    (start : run c 5 (initial c) = ⟨s,310,30⟩)
    (cycle : run c t s = ⟨s,x,y⟩) (m : Nat) (hm : 5 ≤ m) :
    ∃ n a b : Nat, 5+n*t ≤ m ∧ m < 5+(n+1)*t ∧ a ≤ x ∧ b ≤ y ∧
      (volumes c m).a = 310+(n*x+a) ∧ (volumes c m).b = 30+(n*y+b) := by
  let n := (m-5)/t
  let r := (m-5)%t
  have hr : r < t := Nat.mod_lt _ ht
  have H : m = 5+(n*t+r) := by
    have hh : n*t+r = m-5 := by
      dsimp [n,r]
      rw [Nat.mul_comm, Nat.div_add_mod]
    omega
  obtain ⟨ha,hb⟩ := prefixBound c s t x y r cycle (Nat.le_of_lt hr)
  refine ⟨n, (run c r s).a, (run c r s).b, ?_, ?_, ha, hb, ?_⟩
  · omega
  · rw [Nat.succ_mul]; omega
  · unfold volumes
    rw [H, allRounds c s t x y 310 30 start cycle]
    exact ⟨rfl,rfl⟩

theorem burstExact (n : Nat) :
    volumes burst (5+n*13) = ⟨entry,310+n*1865,30+n*247⟩ := by
  have h := allRounds burst entry 13 1865 247 310 30 burstStart burstCycle n 0
  simpa [volumes,run] using h

theorem pacedExact (n : Nat) :
    volumes paced (5+n*14) = ⟨entry,310+n*2003,30+n*267⟩ := by
  have h := allRounds paced entry 14 2003 267 310 30 pacedStart pacedCycle n 0
  simpa [volumes,run] using h

/-- Cross-multiplied epsilon test. Given any reciprocal tolerance 1/k,
the two accumulated volumes must eventually be within that relative error. -/
def EqualShare (c : Config) : Prop :=
  ∀ k : Nat, 0 < k → ∃ N, ∀ m : Nat, N ≤ m →
    let v := volumes c m
    k*v.a ≤ k*v.b+v.b ∧ k*v.b ≤ k*v.a+v.a

theorem burstGap (m : Nat) (hm : 201 ≤ m) :
    7*(volumes burst m).b < (volumes burst m).a := by
  obtain ⟨n,a,b,_,_,_,_,_,_⟩ :=
    rates burst entry 13 1865 247 (by decide) burstStart burstCycle m (by omega)
  omega

theorem pacedGap (m : Nat) (hm : 201 ≤ m) :
    7*(volumes paced m).b < (volumes paced m).a := by
  obtain ⟨n,a,b,_,_,_,_,_,_⟩ :=
    rates paced entry 14 2003 267 (by decide) pacedStart pacedCycle m (by omega)
  omega

theorem refute (c : Config) (h : ∀ m, 201 ≤ m →
    7*(volumes c m).b < (volumes c m).a) : ¬ EqualShare c := by
  intro eq
  obtain ⟨N,H⟩ := eq 1 (by decide)
  have small := (H (N+201) (by omega)).1
  have large := h (N+201) (by omega)
  omega

theorem burstUnfair : ¬ EqualShare burst := refute burst burstGap
theorem pacedUnfair : ¬ EqualShare paced := refute paced pacedGap

end Cubic
