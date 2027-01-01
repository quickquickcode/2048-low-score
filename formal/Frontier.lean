import Policy
namespace Low

-- No encoding assumption: the hypothesis below relates the price returned
-- for the particular board to its full continuation in the inductive model.
def key : Board → Nat
  | [] => 0
  | x::xs => x + 16*key xs

abbrev Table := Nat → Option (Nat × Nat)
def lookup (t : Table) (upper : Bool) (a : Board) :=
  let z := (t (key a)).getD (0,0)
  if upper then z.2 else z.1

def initial (t : Table) (u : Bool) (b : Board) :=
  best (fun a => reward b a + lookup t u a) (moves b)

def fromTable (t : Table) (u : Bool) := startingN (initial t u)

-- Check all legal first slides for all 16*15*4 ordered openings.
def missing (t : Table) :=
  startingN (fun b => if (moves b).all (fun a => (t (key a)).isSome) then 0 else 1)

def continuation (u : Bool) (a : Board) :=
  let q := nsum (approx 74 u 262139) (sites a)
  let d := 10 * (sites a).length
  if u then up q d else q/d

-- The remaining proof obligation is local to first-move afterstates.
-- It does not mention the two final integers or the true game optimum.
def Agree (t : Table) : Prop :=
  AtSites (sites empty) (fun x => AtSites (sites x) (fun b =>
    ∀ a ∈ moves b, ∀ u, lookup t u a = continuation u a))

theorem best_congr {f g : Board → Nat} {xs : List Board}
    (h : ∀ a ∈ xs, f a = g a) : best f xs = best g xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    have b := h a (by simp)
    have rest := ih (fun w hw => h w (List.mem_cons_of_mem _ hw))
    cases xs with
    | nil => exact b
    | cons y ys =>
      conv => lhs; rw [best]
      conv => rhs; rw [best]
      rw [b,rest]

theorem nsum_congr {f g : Board → Nat} {xs : Sites}
    (h : AtSites xs (fun b => f b = g b)) : nsum f xs = nsum g xs := by
  induction xs with
  | nil => rfl
  | cons p ps ih =>
    obtain ⟨a,b⟩ := p
    have eq : f a = g a ∧ f b = g b := h (a,b) (by simp)
    have rest := ih (fun q hq => h q (List.mem_cons_of_mem _ hq))
    rw [nsum,nsum,eq.1,eq.2,rest]

theorem frontier_bridge (t : Table) (ok : Agree t) (u : Bool) :
    fromTable t u = numerator 74 u := by
  have second (x : Board) (sx : Safe x) (mx : mass x ≤ 4)
      (ax : AtSites (sites x) (fun b => ∀ a ∈ moves b, ∀ v,
        lookup t v a = continuation v a)) :
      nsum (initial t u) (sites x) = nsum (approx 74 u horizonSize) (sites x) := by
    apply nsum_congr
    intro p hp
    have aux (b : Board) (mb : mass b ≤ mass x + 4)
        (ab : ∀ a ∈ moves b, ∀ v, lookup t v a = continuation v a) :
        initial t u b = approx 74 u horizonSize b := by
      change initial t u b = approx 74 u (262139+1) b
      rw [approx,if_neg (show ¬2*74 < mass b by omega)]
      apply best_congr
      intro a ha
      exact congrArg (fun z => reward b a + z) (ab a ha u)
    obtain ⟨a,b⟩ := next_sites sx p hp
    exact ⟨aux _ a.2.2.1 (ax p hp).1, aux _ b.2.2.1 (ax p hp).2⟩
  unfold fromTable numerator startingN
  apply nsum_congr
  intro p hp
  obtain ⟨a,b⟩ := next_sites safe_empty p hp
  have zero : mass empty = 0 := by decide
  exact ⟨second _ a.1 (by simpa [zero] using a.2.2.1) (ok p hp).1,
         second _ b.1 (by simpa [zero] using b.2.2.1) (ok p hp).2⟩

end Low
