import Std

/- Each cell is a rank. Zero is empty, 1 is a two, 2 is a four. -/
namespace Low
abbrev Board := List Nat
def face (r : Nat) := if r = 0 then 0 else 2^r
def energy (r : Nat) := face r * (r-1)

def tot (f : Nat → Nat) : Board → Nat
  | [] => 0
  | x :: xs => f x + tot f xs

@[simp] theorem tot_append (f : Nat → Nat) (xs ys : Board) :
    tot f (xs ++ ys) = tot f xs + tot f ys := by
  induction xs with
  | nil => simp [tot]
  | cons x xs ih => simp [tot, ih, Nat.add_assoc]

abbrev mass := tot face
abbrev phi := tot energy
def geCell (k r : Nat) := if k ≤ r then 1 else 0
abbrev ge (k : Nat) := tot (geCell k)

theorem ge_mono (b : Board) (k : Nat) : ge (k+1) b ≤ ge k b := by
  induction b with
  | nil => exact Nat.le_refl 0
  | cons x xs ih =>
    apply Nat.add_le_add _ ih
    unfold geCell
    split <;> split <;> omega

theorem ge_len (b : Board) (k : Nat) : ge k b ≤ b.length := by
  induction b with
  | nil => exact Nat.le_refl 0
  | cons x xs ih =>
    change geCell k x + ge k xs ≤ xs.length + 1
    unfold geCell
    split <;> omega

-- For thresholds k>=2, the number of ranks >= k is at most 18-k.
structure Safe (b : Board) : Prop where
  len : b.length = 16
  bound : ∀ k, 2 ≤ k → ge k b ≤ 18-k

def clip (k r : Nat) := if r = 0 then 0 else 2^(min k r)

theorem clip_step (b : Board) (k : Nat) (hk : 1 ≤ k) :
    tot (clip (k+1)) b = tot (clip k) b + 2^k * ge (k+1) b := by
  induction b with
  | nil => simp [ge, tot]
  | cons r b ih =>
    have cell : clip (k+1) r = clip k r + 2^k * geCell (k+1) r := by
      by_cases h : k+1 ≤ r
      · have hr : r ≠ 0 := by omega
        simp [clip, geCell, h, hr, Nat.min_eq_left h,
          Nat.min_eq_left (show k ≤ r by omega), Nat.pow_succ, Nat.mul_two]
      · simp [clip, geCell, h, Nat.min_eq_right (show r ≤ k by omega),
          Nat.min_eq_right (show r ≤ k+1 by omega)]
    change clip (k+1) r + tot (clip (k+1)) b =
      clip k r + tot (clip k) b + 2^k * (geCell (k+1) r + ge (k+1) b)
    rw [cell, ih, Nat.mul_add]
    omega

def capMass : Nat → Nat
  | 0 => 32
  | k+1 => capMass k + 2^(k+1) * (18-(k+2))

theorem clipped (b : Board) (s : Safe b) (k : Nat) :
    tot (clip (k+1)) b ≤ capMass k := by
  induction k with
  | zero =>
    have aux (xs : Board) : tot (clip 1) xs ≤ 2 * xs.length := by
      induction xs with
      | nil => exact Nat.le_refl 0
      | cons x xs ih =>
        have h : clip 1 x ≤ 2 := by
          cases x <;> simp [clip]
        simp only [tot, List.length_cons]
        omega
    simpa [capMass, s.len] using aux b
  | succ k ih =>
    rw [clip_step b (k+1) (by omega), capMass]
    exact Nat.add_le_add ih (Nat.mul_le_mul_left _ (s.bound (k+2) (by omega)))

theorem last_clip (b : Board) (h : ge 18 b = 0) :
    mass b = tot (clip 17) b ∧ phi b ≤ 16 * mass b := by
  induction b with
  | nil => exact ⟨rfl, Nat.le_refl 0⟩
  | cons x xs ih =>
    change geCell 18 x + ge 18 xs = 0 at h
    have hx : x ≤ 17 := by unfold geCell at h; split at h <;> omega
    obtain ⟨eq, le⟩ := ih (by omega)
    have cx : face x = clip 17 x := by simp [face, clip, Nat.min_eq_right hx]
    have ex : energy x ≤ 16 * face x := by
      unfold energy
      rw [Nat.mul_comm]
      exact Nat.mul_le_mul_right _ (by omega)
    change face x + mass xs = clip 17 x + tot (clip 17) xs ∧
      energy x + phi xs ≤ 16 * (face x + mass xs)
    omega

theorem safe_limits {b : Board} (s : Safe b) :
    mass b ≤ 262140 ∧ phi b ≤ 4194240 := by
  have h := s.bound 18 (by decide)
  obtain ⟨eq, le⟩ := last_clip b (by omega)
  have m := clipped b s 16
  change tot (clip 17) b ≤ 262140 at m
  omega

theorem merge_energy (x : Nat) (hx : x ≠ 0) :
    face (x+1) = face x + face x ∧
    energy (x+1) = energy x + energy x + face (x+1) := by
  cases x with
  | zero => contradiction
  | succ x =>
    simp [face, energy, Nat.pow_succ, Nat.mul_succ, Nat.add_mul]
    <;> omega
end Low
