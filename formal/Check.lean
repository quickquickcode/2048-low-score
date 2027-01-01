import Storage
import Frontier
import Prices

namespace Low

-- Cross multiplication checks the decimal outward rounding and 0.01 target
-- without any rational number interfaces.
theorem integer_checks :
    122102053804 < 122104551288 ∧
    77630395128 * 1572864000 ≤ 122102053804 * 1000000000 ∧
    122104551288 * 1000000000 ≤ 77631982987 * 1572864000 ∧
    (122104551288 - 122102053804) * 100 < 1572864000 ∧
    (122104551288 - 122102053804) * 1000000 < 1588 * 1572864000 := by decide +kernel

-- Closed computations. Each uses kernel normalization, with neither a
-- native decision procedure nor a foreign call to the production solver.
set_option maxHeartbeats 30000000 in
theorem covered : missing prices = 0 := by decide +kernel

set_option maxHeartbeats 30000000 in
theorem lower_replay : fromTable prices false = 122102053804 := by decide +kernel

set_option maxHeartbeats 30000000 in
theorem upper_replay : fromTable prices true = 122104551288 := by decide +kernel

-- Conditional: one must still establish that the supplied afterstate
-- costs match H=74 recurrence at every legal first-move successor.
theorem result_from_frontier (ok : Agree prices) :
    lo ≤ optimum ∧ optimum ≤ hi ∧ hi - lo < 1 / (100 : Rat) := by
  apply published_if_evaluated
  exact ⟨(frontier_bridge _ ok false).symm.trans lower_replay,
         (frontier_bridge _ ok true).symm.trans upper_replay⟩

#print axioms safe_limits
#print axioms merge_energy
#print axioms moves_slide
#print axioms legal_sites
#print axioms next_sites
#print axioms storage
#print axioms word_bounds
#print axioms avg_bounds
#print axioms horizon
#print axioms optimal_policy
#print axioms all_cutoffs
#print axioms opening_weight
#print axioms endpoints
#print axioms integer_checks
#print axioms covered
#print axioms lower_replay
#print axioms upper_replay
#print axioms result_from_frontier
end Low
