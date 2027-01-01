import Spawn
namespace Low

theorem compact_full {b : Board} (h : 0 ∉ b) : compact b = b := by
  unfold compact
  have ok (x : Nat) (hx : x ∈ b) : (x != 0) = true := by
    have : x ≠ 0 := by intro e; exact h (e ▸ hx)
    simpa using this
  rw [List.filter_eq_self.mpr ok, List.filter_eq_nil_iff.mpr, List.append_nil]
  intro x hx
  simp [ok x hx]

theorem fuse_full (b : Board) (h : 0 ∉ fuse b) : fuse b = b := by
  induction b using fuse.induct with
  | case1 => rfl
  | case2 _ => rfl
  | case3 x y rest e _ => rw [fuse,if_pos e] at h; simp at h
  | case4 x y rest e ih =>
    rw [fuse, if_neg e] at h ⊢
    exact congrArg (List.cons x) (ih (fun q => h (List.mem_cons_of_mem _ q)))

theorem row_full (b : Board) (h : 0 ∉ row b) : row b = b := by
  have hf : 0 ∉ fuse (compact b) := fun m => h ((compact_perm _).mem_iff.mpr m)
  have eq := fuse_full _ hf
  have hc : 0 ∉ compact b := eq ▸ hf
  have hb : 0 ∉ b := fun m => hc ((compact_perm _).mem_iff.mpr m)
  unfold row
  rw [compact_full hf,eq,compact_full hb]

theorem left_full (n : Nat) (b : Board) (h : 0 ∉ left n b) : left n b = b := by
  induction n generalizing b with
  | zero => rfl
  | succ n ih =>
    rw [left] at h ⊢
    have ha : 0 ∉ row (b.take 4) := fun x => h (List.mem_append.mpr (.inl x))
    have hb : 0 ∉ left n (b.drop 4) := fun x => h (List.mem_append.mpr (.inr x))
    rw [row_full _ ha,ih _ hb,List.take_append_drop]

theorem no_empty (b : Board) : 0 ∉ b ↔ tot (geCell 1) b = b.length := by
  induction b with
  | nil => simp [tot]
  | cons x xs ih =>
    have le := ge_len xs 1
    change tot (geCell 1) xs ≤ xs.length at le
    simp only [List.mem_cons,not_or,ih,List.length_cons,tot]
    unfold geCell at *
    split <;> omega

theorem Same.full {a b : Board} (h : Same a b) (p : 0 ∉ b) : 0 ∉ a := by
  rw [no_empty] at p ⊢
  rwa [h.totals,h.len] at p

theorem trans_twice (b : Board) : trans (trans b) = b := by
  conv => lhs; arg 1; unfold trans
  split
  · rfl
  · unfold trans; split <;> grind

theorem mirror_twice (b : Board) : mirror (mirror b) = b := by
  conv => lhs; arg 1; unfold mirror
  split
  · rfl
  · unfold mirror; split <;> grind

theorem right_full (b : Board) (h : 0 ∉ right b) : right b = b := by
  unfold right at *
  rw [left_full _ _ ((mirror_same _).full h),mirror_twice]

theorem legal_sites {a b : Board} (h : a ∈ moves b) : 0 < (sites a).length := by
  apply Classical.byContradiction
  intro bad
  have q := sites_count a
  have ha : 0 ∉ a := (no_empty a).mpr (by unfold ge at q; omega)
  obtain ⟨p,n⟩ := List.mem_filter.mp h
  have ne : a ≠ b := by simpa using n
  apply ne
  simp only [List.mem_cons,List.not_mem_nil,or_false] at p
  rcases p with rfl | rfl | rfl | rfl
  · exact left_full _ _ ha
  · exact right_full _ ha
  · rw [left_full _ _ ((trans_same _).full ha),trans_twice]
  · rw [right_full _ ((trans_same _).full ha),trans_twice]

end Low
