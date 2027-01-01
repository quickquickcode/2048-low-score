import Tiles
namespace Low

structure Same (xs ys : Board) : Prop where
  len : ys.length = xs.length
  totals : ∀ f, tot f ys = tot f xs

structure Slide (xs ys : Board) : Prop where
  len : ys.length = xs.length
  eq : mass ys = mass xs
  mono : phi xs ≤ phi ys
  bounded : phi ys ≤ phi xs + mass xs
  count : ∀ k, ge (k+1) ys ≤ ge (k+1) xs ∨ ge (k+1) ys < ge k xs

theorem Slide.safe {x y : Board} (p : Slide x y) (s : Safe x) : Safe y := by
  refine ⟨p.len.trans s.len, ?_⟩
  rintro (_|k) h
  · omega
  rcases p.count k with le | lt
  · exact Nat.le_trans le (s.bound _ h)
  · cases k with
    | zero => omega
    | succ k =>
      have bound : ge (k+1) x ≤ 18-(k+1) := by
        cases k with
        | zero => exact Nat.le_trans (ge_len x _) (by rw [s.len]; decide)
        | succ j => exact s.bound _ (by omega)
      omega

theorem Slide.refl (xs : Board) : Slide xs xs :=
  ⟨rfl,rfl,Nat.le_refl _,Nat.le_add_right _ _,fun _ => Or.inl (Nat.le_refl _)⟩

theorem Slide.wrap {a b c d : Board} (x : Same a b) (p : Slide b c)
    (y : Same c d) : Slide a d := by
  refine ⟨y.len.trans (p.len.trans x.len),
          (y.totals face).trans (p.eq.trans (x.totals face)), ?_, ?_, ?_⟩
  · change tot energy a ≤ tot energy d
    rw [y.totals, ← x.totals]
    exact p.mono
  · change tot energy d ≤ tot energy a + tot face a
    rw [y.totals, ← x.totals energy, ← x.totals face]
    exact p.bounded
  · intro k
    unfold ge
    rw [y.totals, ← x.totals, ← x.totals]
    exact p.count k

theorem Slide.app {a b c d : Board} (x : Slide a b) (y : Slide c d) :
    Slide (a++c) (b++d) := by
  refine ⟨by simp [x.len,y.len], ?_, ?_, ?_, ?_⟩
  · simp only [mass,tot_append]
    exact congr (congrArg Nat.add x.eq) y.eq
  · simpa only [phi,tot_append] using Nat.add_le_add x.mono y.mono
  · have p := x.bounded
    have q := y.bounded
    simp only [phi,mass,tot_append] at p q ⊢
    omega
  · intro k
    have xa := ge_mono a k
    have yc := ge_mono c k
    have hx := x.count k
    have hy := y.count k
    simp only [ge, tot_append] at *
    omega

theorem same_perm {xs ys : Board} (p : ys.Perm xs) : Same xs ys := by
  refine ⟨p.length_eq, ?_⟩
  intro f
  induction p with
  | nil => rfl
  | cons _ _ ih => simp [tot, ih]
  | swap => simp [tot, Nat.add_left_comm]
  | trans _ _ ih jh => exact ih.trans jh

def compact (xs : Board) :=
  xs.filter (· != 0) ++ xs.filter (fun x => !(x != 0))

theorem compact_perm (xs : Board) : (compact xs).Perm xs :=
  List.filter_append_perm (· != 0) xs

-- Paired ranks are both consumed. Insert one zero for the freed square.
def fuse : Board → Board
  | [] => []
  | [x] => [x]
  | x::y::rest =>
    if x = y ∧ x ≠ 0 then (x+1)::0::fuse rest else x::fuse (y::rest)

theorem pair_slide (x : Nat) (h : x ≠ 0) : Slide [x,x] [x+1,0] := by
  obtain ⟨f,e⟩ := merge_energy x h
  refine ⟨rfl, ?_, ?_, ?_, ?_⟩
  · change face (x+1) + (0+0) = face x + (face x+0)
    omega
  · change energy x + (energy x+0) ≤ energy (x+1) + (0+0)
    omega
  · change energy (x+1) + (0+0) ≤ energy x + (energy x+0) + (face x+(face x+0))
    omega
  · intro k
    simp only [ge,tot,geCell]
    grind

theorem fuse_slide (xs : Board) : Slide xs (fuse xs) := by
  induction xs using fuse.induct with
  | case1 => exact Slide.refl _
  | case2 _ => exact Slide.refl _
  | case3 x y rest h ih =>
    rw [fuse, if_pos h]
    rw [← h.1]
    exact (pair_slide x h.2).app ih
  | case4 x y rest h ih =>
    rw [fuse, if_neg h]
    exact (Slide.refl [x]).app ih

def row (xs : Board) := compact (fuse (compact xs))

theorem row_slide (xs : Board) : Slide xs (row xs) :=
  Slide.wrap (same_perm (compact_perm xs)) (fuse_slide _)
    (same_perm (compact_perm _))

def left : Nat → Board → Board
  | 0, xs => xs
  | n+1, xs => row (xs.take 4) ++ left n (xs.drop 4)

theorem left_slide (n : Nat) (xs : Board) : Slide xs (left n xs) := by
  induction n generalizing xs with
  | zero => exact Slide.refl _
  | succ n ih =>
    have p := (row_slide (xs.take 4)).app (ih (xs.drop 4))
    rw [List.take_append_drop] at p
    exact p

-- Two involutions generate all four alignments.
def trans : Board → Board
  | [a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p] => [a,e,i,m,b,f,j,n,c,g,k,o,d,h,l,p]
  | xs => xs

def mirror : Board → Board
  | [a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p] => [d,c,b,a,h,g,f,e,l,k,j,i,p,o,n,m]
  | xs => xs

theorem trans_same (xs : Board) : Same xs (trans xs) := by
  unfold trans
  split
  · exact ⟨rfl, fun f => by simp only [tot]; omega⟩
  · exact ⟨rfl, fun _ => rfl⟩

theorem mirror_same (xs : Board) : Same xs (mirror xs) := by
  unfold mirror
  split
  · exact ⟨rfl, fun f => by simp only [tot]; omega⟩
  · exact ⟨rfl, fun _ => rfl⟩

def right (b : Board) := mirror (left 4 (mirror b))
theorem right_slide (b : Board) : Slide b (right b) :=
  Slide.wrap (mirror_same b) (left_slide _ _) (mirror_same _)

def moves (b : Board) :=
  [left 4 b, right b, trans (left 4 (trans b)), trans (right (trans b))].filter (· != b)

theorem moves_slide (b a : Board) (h : a ∈ moves b) : Slide b a := by
  have p := (List.mem_filter.mp h).1
  simp only [List.mem_cons,List.not_mem_nil,or_false] at p
  rcases p with rfl | rfl | rfl | rfl
  · exact left_slide _ _
  · exact right_slide _
  · exact Slide.wrap (trans_same _) (left_slide _ _) (trans_same _)
  · exact Slide.wrap (trans_same _) (right_slide _) (trans_same _)

def gain (b a : Board) := phi a - phi b
theorem score_exact {b a : Board} (h : a ∈ moves b) :
    phi b + gain b a = phi a := Nat.add_sub_of_le (moves_slide b a h).mono

end Low
