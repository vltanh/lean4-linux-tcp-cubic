module

public import Cubic

@[expose] public section

namespace CubicClaim
open Cubic Cubic.Population Cubic.Delay

theorem burstExact (n : Nat) :
    volumes burst (5 + n * 13) = ⟨entry, 310 + n * 1865, 30 + n * 247⟩ :=
  Cubic.burstExact n

theorem pacedExact (n : Nat) :
    volumes paced (5 + n * 14) = ⟨entry, 310 + n * 2003, 30 + n * 267⟩ :=
  Cubic.pacedExact n

theorem shortExact (n : Nat) :
    volumes shortRTT (6 + n * 45) = ⟨shortEntry, 630 + n * 13024, 150 + n * 3388⟩ :=
  Cubic.shortExact n

theorem burstBound (m : Nat) (hm : 0 < m) :
    1865 * (volumes burst m).b < 247 * (volumes burst m).a :=
  Cubic.Sharp.burstBound m hm

theorem pacedBound (m : Nat) (hm : 0 < m) :
    2003 * (volumes paced m).b < 267 * (volumes paced m).a :=
  Cubic.Sharp.pacedBound m hm

theorem burstOptimal (u v : Nat) (h : v * 1865 < u * 247) :
    ∃ m, 0 < m ∧ v * (volumes burst m).a < u * (volumes burst m).b :=
  Cubic.Sharp.burstOptimal u v h

theorem pacedOptimal (u v : Nat) (h : v * 2003 < u * 267) :
    ∃ m, 0 < m ∧ v * (volumes paced m).a < u * (volumes paced m).b :=
  Cubic.Sharp.pacedOptimal u v h

theorem burstLimit : FromAbove burst 1865 247 :=
  Cubic.burstLimit

theorem pacedLimit : FromAbove paced 2003 267 :=
  Cubic.pacedLimit

theorem burstUnfair : ¬ EqualShare burst :=
  Cubic.burstUnfair

theorem pacedUnfair : ¬ EqualShare paced :=
  Cubic.pacedUnfair

theorem bandNonempty (m : Four) (ha : 0 < m.a) : Band m (fun _ => dot m top) :=
  Cubic.Population.bandNonempty m ha

theorem repeated (m : Four) (l : Nat → Nat) (h : Band m l) (k : Nat) :
    exec m l (5 + k * 14) 0 first = (steady, add ⟨310, 150, 70, 30⟩ (mul k ⟨2003, 1025, 523, 267⟩)) :=
  Cubic.Population.repeated m l h k

theorem crossing (a b : Nat) (ha : a ≤ 1) (hb : b ≤ 1) :
    (∀ t, 1 ≤ t → t < 44 + a → flight 320 a t + flight 80 b t < 400) ∧
    (∀ t, 44 + a ≤ t → t ≤ 45 + a → flight 320 a t = 320 ∧ flight 80 b t = 80) :=
  Cubic.Delay.crossing a b ha hb

theorem volumeStep (p d n : Nat) : volume p d (n + 1) = volume p d n + flight p d n :=
  Cubic.Delay.volumeStep p d n

theorem interval (a b : Nat) (ha : a ≤ 1) (hb : b ≤ 1) :
    volume 320 a (45 + a) = 13024 + 320 * a ∧ volume 80 b (45 + a) = 3388 + 80 * a :=
  Cubic.Delay.interval a b ha hb

theorem shares (a b : Nat → Nat) (ha : ∀ j, a j ≤ 1) (hb : ∀ j, b j ≤ 1) (k : Nat) :
    let z := aggregate a b k
    13024 * z.2 ≤ 3388 * z.1 ∧ 3468 * z.1 ≤ 13344 * z.2 :=
  Cubic.Delay.shares a b ha hb k

end CubicClaim
