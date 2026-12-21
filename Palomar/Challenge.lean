module

public import Std

/-!
# Equal delay, unequal throughput in TCP CUBIC

Each sender delivers its opening window, even on a mark. A mark restarts growth
with zero credit. Time is relative to the first growth ACK. All examples use
one ACK per segment and natural arithmetic on the nonwrapping inputs of the model.
The bounds compare cumulative volumes, including startup and partial blocks.
The delay results take a common signal at the stated peaks as their starting point.
-/

@[expose] public section

namespace Cubic
/-- Lookup values for the integer cube-root approximation. -/
def seeds : List Nat :=
  [0, 54, 54, 54, 118, 118, 118, 118, 123, 129, 134, 138, 143, 147, 151, 156,
   157, 161, 164, 168, 170, 173, 176, 179, 181, 185, 187, 190, 192, 194, 197, 199,
   200, 202, 204, 206, 209, 211, 213, 215, 217, 219, 221, 222, 224, 225, 227, 229,
   231, 232, 234, 236, 237, 239, 240, 242, 244, 245, 246, 248, 250, 251, 252, 254]
/-- Bit length by repeated halving, with a fuel bound of 64 for Linux inputs. -/
def bits64 : Nat → Nat → Nat
  | 0, _ => 0
  | m + 1, a => if a = 0 then 0 else 1 + bits64 m (a / 2)
/-- Integer cube root approximation using the seed table and a truncated Newton step. -/
def root (a : Nat) : Nat :=
  let bits := bits64 64 a
  if bits < 7 then (seeds[a]?.getD 0 + 35) / 64 else
  let b := bits * 84 / 256 - 1
  let z := (seeds[a / 2 ^ (3 * b)]?.getD 0 + 10) * 2 ^ b / 64
  (2 * z + a / (z * (z - 1))) * 341 / 1024
/-- Time to the remembered peak in units of 1/1024 second. -/
def turnTime (peak reduced : Nat) := root ((2 ^ 40 / 410) * (peak - reduced))
/-- Cubic target for peak p at elapsed time ms including the RTT lookahead. -/
def goal (p k ms : Nat) :=
  let t := ms * 1024 / 1000
  let d := 410 * (t - k + (k - t)) ^ 3 / 2 ^ 40
  if t < k then p - d else p + d
/-- Window, remembered peak, turn time, additive credit, Reno estimate, pending segments,
current divisor and the tick and window of the last target calculation. -/
structure Flow where
  w : Nat
  peak : Nat := 0
  k : Nat := 0
  credit : Nat := 0
  est : Nat := 0
  pending : Nat := 0
  divisor : Nat := 0
  lastTick : Nat := 0
  lastWindow : Nat := 0
  deriving Repr, DecidableEq
/-- Fast convergence uses a strict comparison. Old counters are discarded
at reduction or initialization of the following epoch. -/
def restart (s : Flow) : Flow :=
  let p := if s.w < s.peak then s.w * 1741 / 2048 else s.w
  let b := max 2 (s.w * 717 / 1024)
  { w := b, peak := max p b, k := turnTime p b, est := b }
/-- TCP additive increase, including the stale credit test. -/
def ai (s : Flow) (d : Nat) : Flow :=
  let stale := decide (s.divisor ≤ s.credit)
  let q := (if stale then 0 else s.credit) + d
  { s with w := s.w + (if stale then 1 else 0) + q / s.divisor,
           credit := q % s.divisor }
/-- One callback. Epoch ticks begin at one, with the time origin removed
from the cubic calculation. The strict estimate loop takes (a-1)/u steps. -/
def ack (r ms d : Nat) (s : Flow) : Flow :=
  let t := ms + 1
  let a := s.pending + d
  if s.lastWindow = s.w ∧ t - s.lastTick ≤ 31 then
    ai { s with pending := a } d
  else
    let u := s.w * 15 / 8
    let n := (a - 1) / u
    let e := s.est + n
    let v := if t = s.lastTick then s else
      let g := goal s.peak s.k (ms + r)
      let h := if s.w < g then s.w / (g - s.w) else 100 * s.w
      { s with divisor := h, lastTick := t, lastWindow := s.w }
    let h := if s.w < e then min v.divisor (s.w / (e - s.w)) else v.divisor
    ai { v with pending := a - n * u, est := e, divisor := max h 2 } d
/-- Process a flight, with fixed group size capped at the remaining
number of segments. The caller supplies w units of fuel and group ≥ 1. -/
def send (r ms group : Nat) (spread : Bool) (w : Nat) :
    Nat → Nat → Flow → Flow
  | 0, _, s => s
  | f + 1, i, s =>
    if w ≤ i then s else
    let d := min group (w - i)
    let offset := if spread then (i + d - 1) * r / w else 0
    send r ms group spread w f (i + d) (ack r (ms + offset) d s)
/-- Common RTT in ms, marking threshold, head start in rounds, ACK size and pacing flag. -/
structure Config where
  r : Nat
  cap : Nat
  delay : Nat
  group : Nat
  spread : Bool
/-- Round index in startup or within the current growth epoch. -/
inductive Mode where
  | startup (round : Nat)
  | growth (round : Nat)
  deriving Repr, DecidableEq
/-- Phase and controller memory for the early and late senders. -/
structure State where
  mode : Mode
  a : Flow
  b : Flow
  deriving Repr, DecidableEq
/-- Start the early sender at ten segments and the late sender at its prescribed round. -/
def initial (c : Config) : State :=
  ⟨.startup 0, { w := 10 }, { w := if c.delay = 0 then 10 else 0 }⟩
/-- Restart on a mark, double in startup, or acknowledge an unmarked growth flight. -/
def next (c : Config) (s : State) : State :=
  if c.cap ≤ s.a.w + s.b.w then ⟨.growth 0, restart s.a, restart s.b⟩ else
  match s.mode with
  | .startup i =>
    ⟨.startup (i + 1), { w := 2 * s.a.w }, { w := if i + 1 = c.delay then 10 else 2 * s.b.w }⟩
  | .growth j =>
    let fly := fun x : Flow => send c.r (j * c.r) c.group c.spread x.w x.w 0 x
    ⟨.growth (j + 1), fly s.a, fly s.b⟩
/-- Final state and cumulative segment counts for the early and late senders. -/
structure Trace where
  state : State
  a : Nat
  b : Nat
  deriving Repr, DecidableEq
/-- Iterate for n rounds, counting each opening flight including any marked flight. -/
def run (c : Config) : Nat → State → Trace
  | 0, s => ⟨s, 0, 0⟩
  | n + 1, s =>
    let z := run c n (next c s)
    ⟨z.state, s.a.w + z.a, s.b.w + z.b⟩
/-- 300 ms, all ACKs at the opening tick, one per segment. -/
def burst : Config := ⟨300, 180, 3, 1, false⟩
/-- 272 ms, ACKs spread over the round, one per segment. -/
def paced : Config := ⟨272, 180, 3, 1, true⟩
/-- State just after a common mark with opening windows 160 and 20. -/
def entry : State := ⟨.growth 0, restart { w := 160 }, restart { w := 20 }⟩
/-- Trace from the prescribed startup through n rounds. -/
def volumes (c : Config) (n : Nat) := run c n (initial c)
/-- Cross-multiplied epsilon test. Given any reciprocal tolerance 1/k,
the two accumulated volumes must eventually be within that relative error. -/
def EqualShare (c : Config) : Prop :=
  ∀ k : Nat, 0 < k → ∃ N, ∀ m : Nat, N ≤ m →
    let v := volumes c m
    k * v.a ≤ k * v.b + v.b ∧ k * v.b ≤ k * v.a + v.a
/-- For every positive k, the volume ratio eventually lies strictly between x/y
and x/y + 1/k. The product inequalities avoid division by a zero flight. -/
def FromAbove (c : Config) (x y : Nat) : Prop :=
  ∀ k : Nat, 0 < k → ∃ N, ∀ m : Nat, N ≤ m →
    let z := volumes c m
    0 < z.b ∧ x * z.b < y * z.a ∧ k * (y * z.a - x * z.b) < y * z.b
/-- Spread ACKs at 110 ms, with the second sender starting in round two. -/
def shortRTT : Config := ⟨110, 400, 2, 1, true⟩
/-- State immediately after a simultaneous response at (320, 80). -/
def shortEntry : State := ⟨.growth 0, restart { w := 320 }, restart { w := 80 }⟩

namespace Population
/-- Coordinates indexed by the arrival rounds 0, 1, 2 and 3. -/
structure Four where
  a : Nat
  b : Nat
  c : Nat
  d : Nat
  deriving Repr, DecidableEq
/-- Add per-member volumes componentwise. -/
def add (v w : Four) : Four := ⟨v.a + w.a, v.b + w.b, v.c + w.c, v.d + w.d⟩
/-- Scale per-member volumes by the number of blocks. -/
def mul (n : Nat) (v : Four) : Four := ⟨n * v.a, n * v.b, n * v.c, n * v.d⟩
/-- Sum over senders using the cohort multiplicities m. -/
def dot (m v : Four) := m.a * v.a + m.b * v.b + m.c * v.c + m.d * v.d
/-- Simultaneous peaks at a mark. -/
def top : Four := ⟨160, 80, 40, 20⟩
/-- Componentwise upper bounds at unmarked openings on this orbit. -/
def low : Four := ⟨159, 80, 40, 20⟩
/-- At every round the threshold lies above the low sum and at most at the peak sum. -/
def Band (m : Four) (link : Nat → Nat) :=
  ∀ j, dot m low < link j ∧ link j ≤ dot m top
/-- Common phase and a representative controller for each cohort. -/
structure World where
  phase : Mode
  a : Flow
  b : Flow
  c : Flow
  d : Flow
  deriving Repr, DecidableEq
/-- Opening flight per member in each cohort. -/
def windows (s : World) : Four := ⟨s.a.w, s.b.w, s.c.w, s.d.w⟩
/-- Initial opening before the staggered arrivals. -/
def first : World := ⟨.startup 0, { w := 10 }, { w := 0 }, { w := 0 }, { w := 0 }⟩
/-- State following a mark at the simultaneous peaks. -/
def steady : World := ⟨.growth 0, restart { w := 160 }, restart { w := 80 },
  restart { w := 40 }, restart { w := 20 }⟩
/-- Apply one common decision with a 272 ms spread ACK clock. -/
def update (s : World) (marked : Bool) : World :=
  if marked then ⟨.growth 0, restart s.a, restart s.b, restart s.c, restart s.d⟩ else
  match s.phase with
  | .startup j =>
    let dbl := fun (delay : Nat) (f : Flow) =>
      ({ w := if j + 1 = delay then 10 else 2 * f.w } : Flow)
    ⟨.startup (j + 1), dbl 0 s.a, dbl 1 s.b, dbl 2 s.c, dbl 3 s.d⟩
  | .growth j =>
    let step := fun f : Flow => send 272 (j * 272) 1 true f.w f.w 0 f
    ⟨.growth (j + 1), step s.a, step s.b, step s.c, step s.d⟩
/-- Mark when the aggregate opening reaches the threshold for round i. -/
def marked (m : Four) (link : Nat → Nat) (i : Nat) (s : World) :=
  decide (link i ≤ dot m (windows s))
/-- Run n rounds from index i, accumulating volumes per member. -/
def exec (m : Four) (link : Nat → Nat) : Nat → Nat → World → World × Four
  | 0, _, s => (s, ⟨0, 0, 0, 0⟩)
  | n + 1, i, s =>
    let z := exec m link n (i + 1) (update s (marked m link i s))
    (z.1, add (windows s) z.2)
end Population

namespace Delay
/-- A growth flight at age j on the 110 ms spread ACK clock. -/
def step (j : Nat) (x : Flow) : Flow := send 110 (j * 110) 1 true x.w x.w 0 x
/-- Opening window after n unmarked growth flights starting at age j. -/
def atAge : Nat → Nat → Flow → Nat
  | 0, _, s => s.w
  | n + 1, j, s => atAge n (j + 1) (step j s)
/-- Opening t rounds after the first post-signal opening. A lag d leaves d peak
flights before the first reduced flight. Growth then proceeds without a new response. -/
def flight (p d t : Nat) : Nat :=
  if t < d then p else atAge (t - d) 0 (restart { w := p })
/-- Sum the next n openings starting at age j, without further signals. -/
def sumFlights : Nat → Nat → Flow → Nat
  | 0, _, _ => 0
  | n + 1, j, s => s.w + sumFlights n (j + 1) (step j s)
/-- Volume in n rounds following a signal with response lag d. -/
def volume (p d n : Nat) : Nat :=
  min n d * p + sumFlights (n - d) 0 (restart { w := p })
/-- Aggregate the opening flights over k complete intervals for response schedules a and b. -/
def aggregate (a b : Nat → Nat) : Nat → Nat × Nat
  | 0 => (0, 0)
  | k + 1 =>
    let z := aggregate a b k
    (z.1 + volume 320 (a k) (45 + a k), z.2 + volume 80 (b k) (45 + a k))
end Delay
end Cubic

namespace CubicClaim
open Cubic Cubic.Population Cubic.Delay

theorem burstExact (n : Nat) :
    volumes burst (5 + n * 13) = ⟨entry, 310 + n * 1865, 30 + n * 247⟩ := by sorry

theorem pacedExact (n : Nat) :
    volumes paced (5 + n * 14) = ⟨entry, 310 + n * 2003, 30 + n * 267⟩ := by sorry

theorem shortExact (n : Nat) :
    volumes shortRTT (6 + n * 45) = ⟨shortEntry, 630 + n * 13024, 150 + n * 3388⟩ := by sorry

theorem burstBound (m : Nat) (hm : 0 < m) :
    1865 * (volumes burst m).b < 247 * (volumes burst m).a := by sorry

theorem pacedBound (m : Nat) (hm : 0 < m) :
    2003 * (volumes paced m).b < 267 * (volumes paced m).a := by sorry

theorem burstOptimal (u v : Nat) (h : v * 1865 < u * 247) :
    ∃ m, 0 < m ∧ v * (volumes burst m).a < u * (volumes burst m).b := by sorry

theorem pacedOptimal (u v : Nat) (h : v * 2003 < u * 267) :
    ∃ m, 0 < m ∧ v * (volumes paced m).a < u * (volumes paced m).b := by sorry

theorem burstLimit : FromAbove burst 1865 247 := by sorry

theorem pacedLimit : FromAbove paced 2003 267 := by sorry

theorem burstUnfair : ¬ EqualShare burst := by sorry

theorem pacedUnfair : ¬ EqualShare paced := by sorry

theorem bandNonempty (m : Four) (ha : 0 < m.a) : Band m (fun _ => dot m top) := by sorry

theorem repeated (m : Four) (l : Nat → Nat) (h : Band m l) (k : Nat) :
    exec m l (5 + k * 14) 0 first = (steady, add ⟨310, 150, 70, 30⟩ (mul k ⟨2003, 1025, 523, 267⟩)) := by sorry

theorem crossing (a b : Nat) (ha : a ≤ 1) (hb : b ≤ 1) :
    (∀ t, 1 ≤ t → t < 44 + a → flight 320 a t + flight 80 b t < 400) ∧
    (∀ t, 44 + a ≤ t → t ≤ 45 + a → flight 320 a t = 320 ∧ flight 80 b t = 80) := by sorry

theorem volumeStep (p d n : Nat) : volume p d (n + 1) = volume p d n + flight p d n := by sorry

theorem interval (a b : Nat) (ha : a ≤ 1) (hb : b ≤ 1) :
    volume 320 a (45 + a) = 13024 + 320 * a ∧ volume 80 b (45 + a) = 3388 + 80 * a := by sorry

theorem shares (a b : Nat → Nat) (ha : ∀ j, a j ≤ 1) (hb : ∀ j, b j ≤ 1) (k : Nat) :
    let z := aggregate a b k
    13024 * z.2 ≤ 3388 * z.1 ∧ 3468 * z.1 ≤ 13344 * z.2 := by sorry

end CubicClaim
