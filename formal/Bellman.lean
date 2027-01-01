import Round
namespace Low

-- No cutoff and no rounding in the exact rational Bellman value.
-- Units throughout are 1/65536 of a point until the final opening division.
def reward (b a : Board) := unit * gain b a

def value : Nat → Board → Rat
  | 0, _ => 0
  | n+1, b => best (fun a => (reward b a : Rat) + mean (value n) (sites a)) (moves b)

def approx (H : Nat) (upper : Bool) : Nat → Board → Nat
  | 0, _ => 0
  | n+1, b =>
    if 2*H < mass b then (if upper then tailCost else 0)
    else best (fun a =>
      let q := nsum (approx H upper n) (sites a)
      let d := 10 * (sites a).length
      reward b a + if upper then up q d else q/d) (moves b)

def budget (b : Board) := tailCost - unit * phi b

theorem budget_step {a b : Board} (s : Safe b) (ha : a ∈ moves b) :
    reward b a + budget a = budget b := by
  have lev := (safe_limits ((moves_slide b a ha).safe s)).2
  have h := score_exact ha
  unfold budget reward tailCost unit
  omega

theorem next_sites {a : Board} (sa : Safe a) :
    AtSites (sites a) (fun y =>
      Safe y ∧ mass a + 2 ≤ mass y ∧ mass y ≤ mass a + 4 ∧ phi a ≤ phi y) := by
  intro p h
  obtain ⟨x,y⟩ := fill_correct h
  exact ⟨fill_bounds sa x (.inl rfl),fill_bounds sa y (.inr rfl)⟩

theorem value_range (n : Nat) (b : Board) (s : Safe b) :
    Encloses 0 (value n b) (budget b) := by
  induction n generalizing b with
  | zero => simp [value,Encloses,Rat.le_refl,Rat.natCast_nonneg]
  | succ n ih =>
    rw [value]
    apply best_range
    intro a ha
    have sa := (moves_slide b a ha).safe s
    have sub (y : Board) (sy : Safe y) (py : phi a ≤ phi y) :
        Encloses 0 (value n y) (budget a) := by
      have mono : budget y ≤ budget a := by unfold budget unit; omega
      have p := ih y sy
      exact ⟨p.1,Rat.le_trans p.2 (Rat.natCast_le_natCast.mpr mono)⟩
    have m : Encloses 0 (mean (value n) (sites a)) (budget a) := by
      apply mean_range (legal_sites ha)
      intro p hp
      obtain ⟨x,y⟩ := next_sites sa p hp
      exact ⟨sub _ x.1 x.2.2.2,sub _ y.1 y.2.2.2⟩
    constructor
    · have h := m.1
      have g := Rat.natCast_nonneg (a:=reward b a)
      simp only [Rat.natCast_ofNat] at h ⊢
      exact Rat.add_nonneg g h
    · rw [← budget_step s ha,Rat.natCast_add]
      exact Rat.add_le_add_left.mpr m.2

theorem bracket (H n : Nat) (b : Board) (s : Safe b) :
    Encloses (approx H false n b) (value n b) (approx H true n b) := by
  induction n generalizing b with
  | zero => simp [approx,value,Encloses,Rat.le_refl]
  | succ n ih =>
    rw [approx,approx]
    by_cases over : 2*H < mass b
    · rw [if_pos over,if_pos over]
      have p := value_range (n+1) b s
      exact ⟨p.1,Rat.le_trans p.2 (Rat.natCast_le_natCast.mpr (Nat.sub_le _ _))⟩
    · rw [if_neg over,if_neg over,value]
      apply best_bounds
      intro a ha
      have sa := (moves_slide b a ha).safe s
      have hv := legal_sites ha
      have sub : Encloses (nsum (approx H false n) (sites a))
          (qsum (value n) (sites a)) (nsum (approx H true n) (sites a)) := by
        apply sum_bounds
        intro p hp
        obtain ⟨x,y⟩ := next_sites sa p hp
        exact ⟨ih _ x.1,ih _ y.1⟩
      have m := avg_bounds (d:=10*(sites a).length) (by omega) sub
      simp only [Bool.false_eq_true, if_false, if_true, Encloses, Rat.natCast_add]
      exact ⟨Rat.add_le_add_left.mpr m.1,Rat.add_le_add_left.mpr m.2⟩

-- Any longer horizon yields exactly the same full value. A spawn strictly
-- increases mass, so the zero-fuel clause cannot remove a legal reward.
theorem horizon (n : Nat) (b : Board) (s : Safe b) (large : 262140 ≤ mass b + n)
    (extra : Nat) : value (n+extra) b = value n b := by
  induction n generalizing b with
  | zero =>
    have noMove : moves b = [] := by
      apply List.eq_nil_iff_forall_not_mem.mpr
      intro a ha
      have sa := (moves_slide b a ha).safe s
      have h := legal_sites ha
      obtain ⟨p,hp⟩ := List.exists_mem_of_ne_nil _ (List.length_pos_iff.mp h)
      have x := (next_sites sa p hp).1
      have lim := (safe_limits x.1).1
      have eq := (moves_slide b a ha).eq
      have le := x.2.1
      omega
    cases extra <;> simp [value,noMove,best]
  | succ n ih =>
    rw [Nat.succ_add,value,value]
    have aux (as : List Board) (hs : ∀ a ∈ as, a ∈ moves b) :
        best (fun a => (reward b a : Rat) + mean (value (n+extra)) (sites a)) as =
        best (fun a => (reward b a : Rat) + mean (value n) (sites a)) as := by
      have eq (a : Board) (ha : a ∈ moves b) :
          mean (value (n+extra)) (sites a) = mean (value n) (sites a) := by
        have sa := (moves_slide b a ha).safe s
        have em := (moves_slide b a ha).eq
        have sums (t : Sites) (ht : ∀ p ∈ t, p ∈ sites a) :
            qsum (value (n+extra)) t = qsum (value n) t := by
          induction t with
          | nil => rfl
          | cons p ps rest =>
            obtain ⟨x,y⟩ := p
            obtain ⟨hx,hy⟩ := next_sites sa _ (ht (x,y) (by simp))
            have sx : mass a + 2 ≤ mass x := hx.2.1
            have sy : mass a + 2 ≤ mass y := hy.2.1
            rw [qsum,qsum,ih x hx.1 (by omega),ih y hy.1 (by omega),
              rest (fun p h => ht p (List.mem_cons_of_mem _ h))]
        unfold mean
        rw [sums _ (fun _ h => h)]
      induction as with
      | nil => rfl
      | cons a as rest =>
        have he := eq a (hs a (by simp))
        cases as with
        | nil => simp only [best,he]
        | cons x xs =>
          have ht := rest (fun p h => hs p (List.mem_cons_of_mem _ h))
          conv => lhs; rw [best]
          conv => rhs; rw [best]
          rw [he,ht]
    exact aux _ (fun _ h => h)

end Low
