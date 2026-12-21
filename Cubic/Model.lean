import Std

/-! A discrete round model. Arithmetic uses Nat on the nonwrapping inputs of
the certificates. Time is relative to the first growth ACK. Reduction includes
the modeled end of recovery. No claim of C semantics or kernel reachability. -/
namespace Cubic

/-- Lookup values for the integer cube-root approximation. -/
def seeds : List Nat :=
  [0,54,54,54,118,118,118,118,123,129,134,138,143,147,151,156,
   157,161,164,168,170,173,176,179,181,185,187,190,192,194,197,199,
   200,202,204,206,209,211,213,215,217,219,221,222,224,225,227,229,
   231,232,234,236,237,239,240,242,244,245,246,248,250,251,252,254]

def bits64 : Nat → Nat → Nat
  | 0, _ => 0
  | m+1, a => if a = 0 then 0 else 1 + bits64 m (a/2)

def root (a : Nat) : Nat :=
  let bits := bits64 64 a
  if bits < 7 then (seeds[a]?.getD 0 + 35) / 64 else
  let b := bits * 84 / 256 - 1
  let z := (seeds[a / 2^(3*b)]?.getD 0 + 10) * 2^b / 64
  (2*z + a / (z*(z-1))) * 341 / 1024

def turnTime (peak reduced : Nat) := root ((2^40 / 410) * (peak - reduced))

def goal (p k ms : Nat) :=
  let t := ms * 1024 / 1000
  let d := 410 * (t-k + (k-t))^3 / 2^40
  if t < k then p-d else p+d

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
  { s with w := s.w + (if stale then 1 else 0) + q/s.divisor,
           credit := q % s.divisor }

/-- One callback. Epoch ticks begin at one, with the time origin removed
from the cubic calculation. The strict estimate loop takes (a-1)/u steps. -/
def ack (r ms d : Nat) (s : Flow) : Flow :=
  let t := ms+1
  let a := s.pending+d
  if s.lastWindow = s.w ∧ t - s.lastTick ≤ 31 then
    ai {s with pending := a} d
  else
    let u := s.w * 15 / 8
    let n := (a-1)/u
    let e := s.est+n
    let v := if t = s.lastTick then s else
      let g := goal s.peak s.k (ms+r)
      let h := if s.w < g then s.w/(g-s.w) else 100*s.w
      {s with divisor := h, lastTick := t, lastWindow := s.w}
    let h := if s.w < e then min v.divisor (s.w/(e-s.w)) else v.divisor
    ai {v with pending := a-n*u, est := e, divisor := max h 2} d

/-- Process a flight, with fixed group size capped at the remaining
number of segments. The caller supplies w units of fuel and group ≥ 1. -/
def send (r ms group : Nat) (spread : Bool) (w : Nat) :
    Nat → Nat → Flow → Flow
  | 0, _, s => s
  | f+1, i, s =>
    if w ≤ i then s else
    let d := min group (w-i)
    let offset := if spread then (i+d-1)*r/w else 0
    send r ms group spread w f (i+d) (ack r (ms+offset) d s)

structure Config where
  r : Nat
  cap : Nat
  delay : Nat
  group : Nat
  spread : Bool

inductive Mode where
  | startup (round : Nat)
  | growth (round : Nat)
  deriving Repr, DecidableEq

structure State where
  mode : Mode
  a : Flow
  b : Flow
  deriving Repr, DecidableEq

def initial (c : Config) : State :=
  ⟨.startup 0, { w := 10 }, { w := if c.delay = 0 then 10 else 0 }⟩

def next (c : Config) (s : State) : State :=
  if c.cap ≤ s.a.w + s.b.w then ⟨.growth 0, restart s.a, restart s.b⟩ else
  match s.mode with
  | .startup i =>
    ⟨.startup (i+1), {w := 2*s.a.w}, {w := if i+1 = c.delay then 10 else 2*s.b.w}⟩
  | .growth j =>
    let fly := fun x : Flow => send c.r (j*c.r) c.group c.spread x.w x.w 0 x
    ⟨.growth (j+1), fly s.a, fly s.b⟩

structure Trace where
  state : State
  a : Nat
  b : Nat
  deriving Repr, DecidableEq

def run (c : Config) : Nat → State → Trace
  | 0,s => ⟨s,0,0⟩
  | n+1,s =>
    let z := run c n (next c s)
    ⟨z.state, s.a.w + z.a, s.b.w + z.b⟩

theorem append (c : Config) (m n : Nat) (s : State) :
    run c (m+n) s =
    let x := run c m s
    let y := run c n x.state
    ⟨y.state,x.a+y.a,x.b+y.b⟩ := by
  induction m generalizing s with
  | zero => simp [run]
  | succ m ih => simp only [Nat.succ_add, run, ih, Nat.add_assoc]

end Cubic
