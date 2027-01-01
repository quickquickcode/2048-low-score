import Bellman
namespace Low

def baseCost (u : Bool) : Nat := if u then tailCost else 0
def allowance (u : Bool) (m : Nat) :=
  baseCost u + (81 - m/2) * 161 * unit

theorem sum_ceiling {s : Sites} {f : Board → Nat} {c : Nat}
    (h : AtSites s (fun b => f b ≤ c)) : nsum f s ≤ c * (10*s.length) := by
  induction s with
  | nil => simp [nsum]
  | cons p ps ih =>
    obtain ⟨a,b⟩ := p
    have t := ih (fun q hq => h q (List.mem_cons_of_mem _ hq))
    have k : f a ≤ c ∧ f b ≤ c := h (a,b) (by simp)
    simp only [nsum,List.length_cons,Nat.mul_add,Nat.mul_one]
    omega

theorem best_ceiling {xs : List Board} {f : Board → Nat} {c : Nat}
    (h : ∀ b ∈ xs, f b ≤ c) : best f xs ≤ c := by
  induction xs with
  | nil => exact Nat.zero_le _
  | cons b xs ih =>
    have e := h b (by simp)
    have rest := ih (fun a ha => h a (List.mem_cons_of_mem _ ha))
    cases xs with
    | nil => exact e
    | cons a as => rw [best]; split <;> assumption

theorem mean_ceiling (n d c : Nat) (hd : 0 < d) (h : n ≤ c*d) :
    n/d ≤ c ∧ up n d ≤ c + 255 := by
  have cc : ceilQ n d ≤ c := by
    apply (Nat.div_le_iff_le_mul hd).mpr
    omega
  have z := codec (ceilQ n d)
  unfold up
  exact ⟨(Nat.div_le_iff_le_mul hd).mpr (by omega), by omega⟩

-- Induction covers the largest allowed H, including a spawn crossing H by two.
theorem approx_limit (H : Nat) (h : H ≤ 80) (u : Bool) (n : Nat) (b : Board)
    (s : Safe b) : approx H u n b ≤ allowance u (mass b) := by
  induction n generalizing b with
  | zero => exact Nat.zero_le _
  | succ n ih =>
    rw [approx]
    split
    · exact Nat.le_add_right _ _
    · next under =>
      apply best_ceiling
      intro a ha
      have p := moves_slide b a ha
      have sa := p.safe s
      have m := p.eq
      have g := p.bounded
      have cost : reward b a ≤ 160*unit := by
        unfold reward gain unit
        omega
      let c := baseCost u + (80 - mass b/2) * 161 * unit
      have child (y : Board) (sy : Safe y) (inc : mass a + 2 ≤ mass y) :
          approx H u n y ≤ c := by
        apply Nat.le_trans (ih y sy)
        unfold c allowance unit
        omega
      have total : nsum (approx H u n) (sites a) ≤ c*(10*(sites a).length) := by
        apply sum_ceiling
        intro q hq
        obtain ⟨x,y⟩ := next_sites sa q hq
        exact ⟨child _ x.1 x.2.1, child _ y.1 y.2.1⟩
      have lim := mean_ceiling _ _ _ (Nat.mul_pos (by decide) (legal_sites ha)) total
      have space : allowance u (mass b) = c + 161*unit := by
        unfold c allowance unit
        omega
      rw [space]
      dsimp only
      unfold unit at cost ⊢
      split <;> omega

theorem word_bounds (H : Nat) (h : H ≤ 80) (n : Nat) (b : Board)
    (s : Safe b) (m : 2 ≤ mass b) :
    approx H false n b < 2^31 ∧
    pack (approx H true n b) < 2^32 ∧
    160 * approx H true n b + 159 < 2^64 ∧
    24000 * approx H true n b < 2^64 := by
  have lower := approx_limit H h false n b s
  have upper := approx_limit H h true n b s
  simp only [allowance,baseCost,Bool.false_eq_true,if_false,if_true,unit] at lower upper
  constructor
  · omega
  · apply storage
    unfold unit
    omega
end Low
