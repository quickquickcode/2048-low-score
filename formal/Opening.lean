import Bellman
namespace Low

-- The two initial spawns are averaged together; no rounding between them.
def startingN (f : Board → Nat) :=
  nsum (fun a => nsum f (sites a)) (sites empty)
def startingQ (f : Board → Rat) :=
  qsum (fun a => qsum f (sites a)) (sites empty)

theorem opening_weight : startingN (fun _ => 1) = 24000 := by decide +kernel

abbrev horizonSize := 262140
abbrev denom : Nat := 24000 * unit
def numerator (H : Nat) (u : Bool) := startingN (approx H u horizonSize)
def optimum : Rat := startingQ (value horizonSize) / (denom : Rat)

theorem opening_bracket (H : Nat) :
    Encloses (numerator H false) (startingQ (value horizonSize)) (numerator H true) := by
  unfold numerator startingQ startingN
  apply sum_bounds
  have second (b : Board) (hb : Safe b) :
      Encloses (nsum (approx H false horizonSize) (sites b))
        (qsum (value horizonSize) (sites b))
        (nsum (approx H true horizonSize) (sites b)) := by
    apply sum_bounds
    intro p hp
    obtain ⟨x,y⟩ := next_sites hb p hp
    exact ⟨bracket _ _ _ x.1, bracket _ _ _ y.1⟩
  intro p hp
  obtain ⟨x,y⟩ := next_sites safe_empty p hp
  exact ⟨second _ x.1,second _ y.1⟩

theorem divide_mono {x y : Rat} (h : x ≤ y) (d : Nat) (p : 0 < d) :
    x / (d : Rat) ≤ y / (d : Rat) := by
  have hd := Rat.natCast_pos.mpr p
  apply Rat.le_of_mul_le_mul_right _ hd
  rw [Rat.div_mul_cancel (Rat.ne_of_gt hd), Rat.div_mul_cancel (Rat.ne_of_gt hd)]
  exact h

theorem all_cutoffs (H : Nat) :
    (numerator H false : Rat) / denom ≤ optimum ∧
    optimum ≤ (numerator H true : Rat) / denom :=
  ⟨divide_mono (opening_bracket H).1 _ (by decide),
   divide_mono (opening_bracket H).2 _ (by decide)⟩

-- Exact rational endpoints from the published computation.
def lo : Rat := 122102053804 / 1572864000
def hi : Rat := 122104551288 / 1572864000
theorem endpoints :
    77630395128 / (1000000000 : Rat) ≤ lo ∧
    hi ≤ 77631982987 / (1000000000 : Rat) ∧
    0 < hi - lo ∧ hi - lo < 1588 / (1000000 : Rat) ∧
    hi - lo < 1 / (100 : Rat) ∧
    77625 / (1000 : Rat) < lo ∧ hi < 77635 / (1000 : Rat) := by decide +kernel

-- These are evaluation obligations, not axioms. Neither log files nor a
-- native executable are imported into the logic as witnesses.
def Evaluated74 : Prop :=
  numerator 74 false = 122102053804 ∧ numerator 74 true = 122104551288

theorem published_if_evaluated (h : Evaluated74) :
    lo ≤ optimum ∧ optimum ≤ hi ∧ hi - lo < 1 / (100 : Rat) := by
  have r := all_cutoffs 74
  rw [h.1,h.2] at r
  exact ⟨r.1,r.2,endpoints.2.2.2.2.1⟩

end Low
