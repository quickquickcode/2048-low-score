# Lean 4 形式化验证

**已验证数学模型、截断定理和开局计算。H=74 的数值结论仍有一个未消除的计算前提。**

用 Lean 4.24.0 及其标准库编写。证明采用自然数和精确有理数，不依赖浮点运算或训练权重。[验证入口](Check.lean)列出了内核检查的定理和公理依赖。[上层数学说明](../BOUND.md)给出了相同问题的数学推导。[检查记录](audit.txt)列出了审计结果。

## 已经证明了什么

| 层次 | Lean 中的对象 | 结论 |
|---|---|---|
| 面值与势函数 | [Tiles](Tiles.lean) · `safe_limits`、`merge_energy` | 总和至多为 262140，势函数至多为 4194240。合并产生的势函数增量等于得分。 |
| 玩家操作 | [Moves](Moves.lean) · [Holes](Holes.lean) | 每行压实、配对合并、再压实。用反射和转置实现四个方向。合法操作保持总和与方块大小约束，留下至少一个空格。 |
| 环境操作 | [Spawn](Spawn.lean) · `next_sites` | 每个空格对应两个可能的棋盘。补块使总和增加 2 或 4，保持大小约束，势函数不减。 |
| 期望最优值 | [Policy](Policy.lean) · `optimal_policy` | 对形式模型中的有限有理概率混合及随历史变化的后续决策，Bellman 最小值可以达到，任何允许的决策都不能更低。 |
| 游戏长度与尾部 | [Bellman](Bellman.lean) · `horizon`、`value_range` | 总和严格增加，262140 步已覆盖整局。任意安全棋盘的最小剩余期望在 0 和常数上界减去当前势函数之间。 |
| 舍入与范围 | [Round](Round.lean) · [Storage](Storage.lean) | 下取整、上取整及高值压缩均保持包围关系。证明 H ≤ 80 时指定的定点值和加权和的数学范围。 |
| 截断定理 | [Opening](Opening.lean) · `all_cutoffs` | 对任意 H，Lean 定义的两条定点递推结果除以 1572864000 后夹住精确期望。 |
| 开局数值 | [Check](Check.lean) · `covered`、`lower_replay`、`upper_replay` | 给定表覆盖所有合法首步。内核枚举 16 × 15 × 4 种有序开局，计算合并分和各方向代价并取最小值，得到分子 122102053804 与 122104551288。 |
| 分数比较 | [Check](Check.lean) · `integer_checks` | 用整数交叉相乘验证向外显示的两个端点、宽度小于 0.001588 和小于 0.01。 |

棋盘为按行排列的 16 个自然数。0 表示空格，正数 r 表示面值 2 的 r 次幂。对每个 k ≥ 2，安全条件要求秩至少为 k 的方块数至多为 18 − k（自然数减法）。这一表述等价于限制降序排列的方块面值，便于逐行证明。棋盘外观和网页引擎不在模型内。

## 数值结果在哪里依赖外部计算

[Prices.lean](Prices.lean) 是 136 个首步滑动后、下一个方块生成前的局面及其定点估值。它只包含数据。内核从这些数据向开局回推，直接校验两条整数等式。这能发现遗漏的首步局面及改变加权结果的错误。

最终的定理有一个显式参数。

```lean
theorem result_from_frontier (ok : Agree prices) :
    lo ≤ optimum ∧ optimum ≤ hi ∧ hi - lo < 1 / (100 : Rat)
```

[Agree](Frontier.lean) 要求每个首步后局面的两项估值都等于 Lean 在 H=74 定义的后续递推值。该条件没有放进公理列表，也没有由内核证明。要消除它，需要验证从截断边界回推到这些局面的全部相关状态，或给出其他可检查的上下界证书。现有逐层日志只含槽位数和终值，无法逐个验证 Bellman 方程。C++ 的索引、对称压缩、多线程实现与 Lean 规则的等价性仍需依赖外部复算。两个 C++ 实现的结果一致提供了额外证据。

[Policy.lean](Policy.lean) 的数值类型为有理数，随机策略允许有限次有理概率混合。对任意实数概率混合的推广仍采用数学说明中的凸组合论证。证明也不涉及随机数生成器的统计质量。

## 复现

在仓库根目录运行。证明检查需要 Python 3 和 Lean 4.24.0。使用 elan 时，脚本在 `formal/` 中运行 Lean，读取这里的 [lean-toolchain](lean-toolchain)。也可以通过环境变量 `LEAN` 指定可执行文件。如果找不到 PATH 中的 Lean，脚本会查找本地 `build/lean-4.24.0-darwin_aarch64/bin/lean`。

```sh
make formal
```

检查脚本从空的构建目录开始，逐个编译模块，对最后一个模块使用 `--trust=0` 和警告即错误。整数比较、开局权重、覆盖检查和两个分子均使用 `decide +kernel`，要求公理依赖为空。其他被审计定理至多使用 Lean 的三项标准公理 `propext`、`Classical.choice`、`Quot.sound`。显式的定理前提不会出现在公理报告中，需要同时阅读定理类型。

下列操作独立于 Lean 内核检查。第一条使用现有四份日志，第二条重新运行两次 C++ 主求解器，需要 C++17、Make 和约 7 GiB 可用内存。第二条会生成临时文件并逐字节比较已提交的估值表，不会改写证明输入。

```sh
python3 tests/interval.py audit
make formal-data WORKERS=4
```

如需同时重跑另一个 C++ 实现，可使用 `make verify-interval H=74 WORKERS=4`。
