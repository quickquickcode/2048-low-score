import Moves
namespace Low

-- The two boards in each pair put a 2 or a 4 in the very same empty cell.
abbrev Sites := List (Board × Board)
def sites : Board → Sites
  | [] => []
  | x::xs =>
    let rest := (sites xs).map (fun (a,b) => (x::a,x::b))
    if x = 0 then (1::xs,2::xs)::rest else rest

def Filled (x y : Board) (r : Nat) : Prop :=
  y.length = x.length ∧ ∀ f, tot f y + f 0 = tot f x + f r

theorem filled_cons {x y : Board} {r : Nat} (h : Filled x y r) (v : Nat) :
    Filled (v::x) (v::y) r := by
  refine ⟨by simp [h.1], fun f => ?_⟩
  have := h.2 f
  simp only [tot]
  omega

theorem fill_correct {b : Board} {p : Board × Board} (h : p ∈ sites b) :
    Filled b p.1 1 ∧ Filled b p.2 2 := by
  induction b generalizing p with
  | nil => simp [sites] at h
  | cons x xs ih =>
    simp only [sites] at h
    split at h
    · next hx =>
      subst x
      rcases List.mem_cons.mp h with rfl | mem
      · constructor <;> refine ⟨rfl, fun f => ?_⟩ <;> simp only [tot] <;> omega
      · obtain ⟨q,hq,rfl⟩ := List.mem_map.mp mem
        exact ⟨filled_cons (ih hq).1 _, filled_cons (ih hq).2 _⟩
    · obtain ⟨q,hq,rfl⟩ := List.mem_map.mp h
      exact ⟨filled_cons (ih hq).1 _, filled_cons (ih hq).2 _⟩

theorem sites_count (b : Board) :
    (sites b).length + ge 1 b = b.length := by
  induction b with
  | nil => rfl
  | cons x xs ih =>
    simp only [sites,List.length_cons,ge,tot,geCell] at *
    split <;> simp only [List.length_cons,List.length_map] <;> split <;> omega

theorem fill_bounds {x y : Board} {r : Nat} (s : Safe x)
    (h : Filled x y r) (hr : r=1 ∨ r=2) :
    Safe y ∧ mass x + 2 ≤ mass y ∧ mass y ≤ mass x + 4 ∧ phi x ≤ phi y := by
  have len := h.1.trans s.len
  have sy : Safe y := by
    refine ⟨len, fun k hk => ?_⟩
    by_cases h2 : k = 2
    · subst k
      exact Nat.le_trans (ge_len y _) (by rw [len]; decide)
    · have a := h.2 (geCell k)
      have z : geCell k 0 = 0 := if_neg (by omega)
      have e : geCell k r = 0 := if_neg (by omega)
      rw [z,e] at a
      have bound := s.bound k hk
      unfold ge at *
      omega
  have m := h.2 face
  have p := h.2 energy
  change mass y + 0 = mass x + face r at m
  change phi y + 0 = phi x + energy r at p
  refine ⟨sy, ?_⟩
  rcases hr with rfl | rfl
  · change mass y + 0 = mass x + 2 at m
    omega
  · change mass y + 0 = mass x + 4 at m
    omega

def empty : Board := List.replicate 16 0

theorem safe_empty : Safe empty := by
  refine ⟨by decide, fun k hk => ?_⟩
  have z : geCell k 0 = 0 := if_neg (by omega)
  have hz (n : Nat) : ge k (List.replicate n 0) = 0 := by
    induction n with
    | zero => rfl
    | succ n ih =>
      rw [List.replicate_succ]
      change geCell k 0 + ge k _ = 0
      rw [z,ih]
  unfold empty
  rw [hz]
  exact Nat.zero_le _

end Low
