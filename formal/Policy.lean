import Opening
namespace Low

-- A finite randomization of legal actions, including deterministic choices.
inductive Choice (b : Board) (f : Board → Rat) : Rat → Prop where
  | stop (h : moves b = []) : Choice b f 0
  | pick (a : Board) (h : a ∈ moves b) : Choice b f (f a)
  | mix {x y p q : Rat} (px : 0 ≤ p) (qy : 0 ≤ q) (total : p+q = 1)
      (l : Choice b f x) (r : Choice b f y) : Choice b f (p*x+q*y)

-- Continuations may depend on the whole path. A decision is made before
-- seeing the spawn, and may depend on the chosen action only after that.
inductive Play : Nat → Board → Rat → Prop where
  | zero (b : Board) : Play 0 b 0
  | step {n : Nat} {b : Board} {x : Rat} (k : Board → Board → Rat)
      (child : ∀ a ∈ moves b, ∀ p ∈ sites a,
        ∀ t ∈ [p.1,p.2], Play n t (k a t))
      (act : Choice b (fun a => (reward b a : Rat) + mean (k a) (sites a)) x) :
      Play (n+1) b x

theorem argmin (f : Board → Rat) (xs : List Board) (h : xs ≠ []) :
    ∃ a ∈ xs, best f xs = f a := by
  induction xs with
  | nil => contradiction
  | cons a xs ih =>
    cases xs with
    | nil => exact ⟨a, by simp, rfl⟩
    | cons b bs =>
      obtain ⟨w,hw,eq⟩ := ih (by simp)
      rw [best]
      split
      · exact ⟨a, by simp,rfl⟩
      · exact ⟨w,List.mem_cons_of_mem _ hw,eq⟩

theorem min_le_action (f : Board → Rat) (xs : List Board) (w : Board)
    (h : w ∈ xs) : best f xs ≤ f w := by
  induction xs with
  | nil => simp at h
  | cons a xs ih =>
    cases xs with
    | nil =>
      have eq : w = a := by simpa using h
      subst w
      exact Rat.le_refl
    | cons b bs =>
      rw [best]
      rcases List.mem_cons.mp h with rfl | mem
      · split <;> grind
      · have := ih mem
        split <;> grind

theorem attained (n : Nat) (b : Board) : Play n b (value n b) := by
  induction n generalizing b with
  | zero => exact .zero b
  | succ n ih =>
    refine .step (fun _ => value n) (fun _ _ _ _ t _ => ih t) ?_
    rw [value]
    by_cases h : moves b = []
    · rw [h]
      exact .stop h
    · obtain ⟨w,hw,eq⟩ := argmin
        (fun a => (reward b a : Rat) + mean (value n) (sites a)) (moves b) h
      rw [eq]
      exact .pick w hw

theorem sum_mono {f g : Board → Rat} {s : Sites}
    (h : AtSites s (fun y => f y ≤ g y)) : qsum f s ≤ qsum g s := by
  induction s with
  | nil => exact Rat.le_refl
  | cons p ps ih =>
    obtain ⟨a,b⟩ := p
    have m := ih (fun q hq => h q (List.mem_cons_of_mem _ hq))
    have hn : f a ≤ g a ∧ f b ≤ g b := h (a,b) (by simp)
    rw [qsum,qsum]
    grind

theorem choice_min {x : Rat} {b : Board} {f g : Board → Rat}
    (m : ∀ a ∈ moves b, f a ≤ g a) (c : Choice b g x) : best f (moves b) ≤ x := by
  induction c with
  | stop h => rw [h]; exact Rat.le_refl
  | pick a h => exact Rat.le_trans (min_le_action _ _ a h) (m a h)
  | @mix x y p q hp hq total _ _ l r =>
    have e : p*best f (moves b) + q*best f (moves b) = best f (moves b) := by
      rw [← Rat.add_mul, total, Rat.one_mul]
    have lp := Rat.mul_le_mul_of_nonneg_left l hp
    have rq := Rat.mul_le_mul_of_nonneg_left r hq
    grind

theorem minimal {n : Nat} {b : Board} {x : Rat} (p : Play n b x) :
    value n b ≤ x := by
  induction n generalizing b x with
  | zero => cases p; exact Rat.le_refl
  | succ n ih =>
    cases p with
    | step k child act =>
      rw [value]
      apply choice_min _ act
      intro a ha
      apply Rat.add_le_add_left.mpr
      apply divide_mono _ _ (Nat.mul_pos (by decide) (legal_sites ha))
      apply sum_mono
      intro t ht
      have m := child a ha t ht
      exact ⟨ih (m t.1 (by simp)), ih (m t.2 (by simp))⟩

def Possible (x : Rat) : Prop :=
  ∃ f : Board → Rat,
    AtSites (sites empty) (fun a => AtSites (sites a)
      (fun b => Play horizonSize b (f b))) ∧
    x = startingQ f / (denom : Rat)

theorem optimal_policy : Possible optimum ∧ ∀ x, Possible x → optimum ≤ x := by
  constructor
  · refine ⟨value horizonSize, ?_, rfl⟩
    have sub (a : Board) : AtSites (sites a)
        (fun b => Play horizonSize b (value horizonSize b)) :=
      fun p _ => ⟨attained horizonSize p.1,attained horizonSize p.2⟩
    exact fun _ _ => ⟨sub _,sub _⟩
  · rintro x ⟨f,h,rfl⟩
    apply divide_mono _ _ (by decide)
    apply sum_mono
    have aux (a : Board) (ha : AtSites (sites a)
        (fun b => Play horizonSize b (f b))) :
        qsum (value horizonSize) (sites a) ≤ qsum f (sites a) :=
      sum_mono (fun p hp => ⟨minimal (ha p hp).1, minimal (ha p hp).2⟩)
    intro p hp
    exact ⟨aux _ (h p hp).1,aux _ (h p hp).2⟩

end Low
