import Holes
namespace Low

abbrev unit : Nat := 65536
abbrev tailCost : Nat := 4194304 * unit
def ceilQ (n d : Nat) := (n + d - 1) / d
def pack (n : Nat) := if n < 2147483648 then n else 2147483648 + ceilQ n 256
def unpack (v : Nat) := if v < 2147483648 then v else (v-2147483648)*256
def up (n d : Nat) := unpack (pack (ceilQ n d))

theorem ceil_spec (n d : Nat) (h : 0 < d) :
    n ≤ ceilQ n d * d ∧ ceilQ n d * d < n+d := by
  have a := Nat.div_add_mod (n+d-1) d
  have b := Nat.mod_lt (n+d-1) h
  unfold ceilQ
  rw [Nat.mul_comm _ d]
  omega

theorem codec (n : Nat) : n ≤ unpack (pack n) ∧ unpack (pack n) < n+256 := by
  have h := ceil_spec n 256 (by decide)
  unfold pack unpack
  split <;> (try split) <;> omega

theorem storage (x : Nat) (h : x ≤ tailCost + 80*161*unit) :
    pack x < 2^32 ∧ 160*x+159 < 2^64 ∧ 24000*x < 2^64 := by
  have r := ceil_spec x 256 (by decide)
  unfold pack
  unfold tailCost unit at h
  split <;> omega

theorem upward (n d : Nat) (hd : 0 < d) : n ≤ up n d * d :=
  Nat.le_trans (ceil_spec n d hd).1 (Nat.mul_le_mul_right _ (codec _).1)

-- Exact expectations are rational numbers in the same units as the integers.
def Encloses (l : Nat) (x : Rat) (u : Nat) := (l : Rat) ≤ x ∧ x ≤ (u : Rat)

theorem avg_bounds {l u d : Nat} {x : Rat} (hd : 0 < d) (h : Encloses l x u) :
    Encloses (l/d) (x / (d : Rat)) (up u d) := by
  have pd := Rat.natCast_pos.mpr hd
  have nz := Rat.ne_of_gt pd
  constructor
  · apply Rat.le_of_mul_le_mul_right _ pd
    rw [Rat.div_mul_cancel nz, ← Rat.natCast_mul]
    exact Rat.le_trans (Rat.natCast_le_natCast.mpr (Nat.div_mul_le_self _ _)) h.1
  · apply Rat.le_of_mul_le_mul_right _ pd
    rw [Rat.div_mul_cancel nz, ← Rat.natCast_mul]
    exact Rat.le_trans h.2 (Rat.natCast_le_natCast.mpr (upward _ _ hd))

def nsum (f : Board → Nat) : Sites → Nat
  | [] => 0
  | (a,b)::xs => 9*f a + f b + nsum f xs

def qsum (f : Board → Rat) : Sites → Rat
  | [] => 0
  | (a,b)::xs => 9*f a + f b + qsum f xs

def AtSites (s : Sites) (P : Board → Prop) :=
  ∀ p ∈ s, P p.1 ∧ P p.2

theorem sum_bounds {l u : Board → Nat} {f : Board → Rat} {s : Sites}
    (h : AtSites s (fun b => Encloses (l b) (f b) (u b))) :
    Encloses (nsum l s) (qsum f s) (nsum u s) := by
  induction s with
  | nil => simp [Encloses,nsum,qsum,Rat.le_refl]
  | cons p ps ih =>
    obtain ⟨a,b⟩ := p
    obtain ⟨ha,hb⟩ := h (a,b) (by simp)
    have ht := ih (fun q hq => h q (List.mem_cons_of_mem _ hq))
    simp only [Encloses,nsum,qsum,Rat.natCast_add,Rat.natCast_mul,
      Rat.natCast_ofNat] at ha hb ht ⊢
    grind

theorem sum_constant (s : Sites) (c : Nat) :
    nsum (fun _ => c) s = c * (10 * s.length) := by
  induction s with
  | nil => simp [nsum]
  | cons p ps ih =>
    obtain ⟨a,b⟩ := p
    simp only [nsum,List.length_cons,ih,Nat.mul_add,Nat.mul_one]
    omega

def mean (f : Board → Rat) (s : Sites) := qsum f s / (↑(10*s.length) : Rat)

theorem mean_range {s : Sites} {f : Board → Rat} {c : Nat}
    (pos : 0 < s.length) (h : AtSites s (fun b => Encloses 0 (f b) c)) :
    Encloses 0 (mean f s) c := by
  have p := sum_bounds (l:=fun _ => 0) (u:=fun _ => c) h
  rw [sum_constant,sum_constant] at p
  have pd := Rat.natCast_pos.mpr (show 0 < 10*s.length by omega)
  unfold mean
  constructor
  · apply Rat.le_of_mul_le_mul_right _ pd
    rw [Rat.div_mul_cancel (Rat.ne_of_gt pd), ← Rat.natCast_mul]
    exact p.1
  · apply Rat.le_of_mul_le_mul_right _ pd
    rw [Rat.div_mul_cancel (Rat.ne_of_gt pd), ← Rat.natCast_mul]
    exact p.2

-- Argmin on a nonempty list. A terminal board contributes zero.
def best {α : Type} [LE α] [DecidableLE α] [OfNat α 0] (f : Board → α) :
    List Board → α
  | [] => 0
  | [a] => f a
  | a::b::bs =>
    let rest := best f (b::bs)
    if f a ≤ rest then f a else rest

theorem best_bounds {l u : Board → Nat} {f : Board → Rat} {xs : List Board}
    (h : ∀ b ∈ xs, Encloses (l b) (f b) (u b)) :
    Encloses (best l xs) (best f xs) (best u xs) := by
  induction xs with
  | nil => simp [best,Encloses,Rat.le_refl]
  | cons a xs ih =>
    have ha := h a (by simp)
    have ht := ih (fun b hb => h b (List.mem_cons_of_mem _ hb))
    cases xs with
    | nil => exact ha
    | cons b bs =>
      have step (n : Board → Nat) :
          (↑(best n (a::b::bs)) : Rat) =
            if (n a : Rat) ≤ ↑(best n (b::bs)) then ↑(n a) else ↑(best n (b::bs)) := by
        rw [best]
        simp only [Rat.natCast_le_natCast]
        split <;> rfl
      unfold Encloses at *
      have eq : best f (a::b::bs) = if f a ≤ best f (b::bs) then f a else best f (b::bs) := by rw [best]
      rw [step l, step u, eq]
      grind

theorem best_range {xs : List Board} {f : Board → Rat} {c : Nat}
    (h : ∀ b ∈ xs, Encloses 0 (f b) c) : Encloses 0 (best f xs) c := by
  induction xs with
  | nil => simpa [Encloses,best,Rat.le_refl] using (Rat.natCast_nonneg (a:=c))
  | cons a xs ih =>
    have ha := h a (by simp)
    have ht := ih (fun b hb => h b (List.mem_cons_of_mem _ hb))
    cases xs with
    | nil => exact ha
    | cons b bs => rw [best]; split <;> assumption

end Low
