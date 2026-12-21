module

public import Cubic.Sharp

@[expose] public section

/-! Ratios of cumulative volumes at arbitrary round boundaries. -/
namespace Cubic

/-- A uniform bound on the cross product error and linear denominator growth suffice. -/
theorem ofRemainder (c : Config) (x y t d : Nat)
    (pos : 0 < y)
    (bound : ∀ m, 0 < m → x * (volumes c m).b < y * (volumes c m).a)
    (remainder : ∀ m, 5 ≤ m →
      y * (volumes c m).a - x * (volumes c m).b ≤ d ∧
      m < 5 + (volumes c m).b * t) :
    FromAbove c x y := by
  intro k _
  refine ⟨5 + k * d * t, ?_⟩
  intro m hm
  obtain ⟨error, growth⟩ := remainder m (by omega)
  have lower : k * d < (volumes c m).b := by
    apply Nat.lt_of_not_ge
    intro h
    have := Nat.mul_le_mul_right t h
    omega
  exact ⟨by omega, bound m (by omega), Nat.lt_of_le_of_lt (Nat.mul_le_mul_left k error)
    (Nat.lt_of_lt_of_le lower (Nat.le_mul_of_pos_left _ pos))⟩

/-- Corollary 3.2, including prefixes ending inside a paced block. -/
theorem pacedLimit : FromAbove paced 2003 267 := by
  apply ofRemainder paced 2003 267 14 (267 * (310 + 2003)) (by decide) Sharp.pacedBound
  intro m hm
  obtain ⟨n, a, b, _, _, _, _, _, _⟩ :=
    rates paced entry 14 2003 267 (by decide) pacedStart pacedCycle m hm
  omega

/-- Corollary 3.2, including prefixes ending inside a batch block. -/
theorem burstLimit : FromAbove burst 1865 247 := by
  apply ofRemainder burst 1865 247 13 (247 * (310 + 1865)) (by decide) Sharp.burstBound
  intro m hm
  obtain ⟨n, a, b, _, _, _, _, _, _⟩ :=
    rates burst entry 13 1865 247 (by decide) burstStart burstCycle m hm
  omega

end Cubic
