![2048 Low Score — a nearly full board of small tiles](docs/hero.png)

<div align="center">

**How little can you score in 2048 if you have to play to the end?**

[数学证明](BOUND.md) · [复算区间](#复算数学区间) · [运行模型](#快速使用) · [4 分回放](results/replay.md)

</div>

## 最低期望终局得分约为 77.63 分

把 2048 的目标反过来。每一步都必须合法，直到棋盘再也滑不动为止。玩家只能看到已经生成的方块。面对未知的下一块，怎样才能尽量少合并、少得分？

| 指标 | 得分 |
|---|---:|
| [理论下界](BOUND.md) | **77.630395128** |
| [理论上界](BOUND.md) | **77.631982987** |
| [上下界间距](results/bounds.csv) | **< 0.001588** |
| [V2 均分 · 262,144 局](results/heldout.csv.gz) | 77.6895 |
| [样本最低 · 15 步](results/replay.md) | 4 |

The optimal expected final score under standard 4×4 rules lies in **[77.630395128, 77.631982987]**. The proof uses integer dynamic programming. The bundled player and its benchmark are separate experiments.

**[Lean 4 形式化验证](formal/README.md)** 已检查棋盘规则、最优性、截断与舍入定理，并从 136 个首步后局面的估值重新计算两个整数分子。完整数值结论仍依赖这些估值的正确性，详见[尚待证明的前提](formal/Frontier.lean)。

## 复算数学区间

每次合并都保持棋盘数字总和不变，随机补块才会让它增加 2 或 4。按总和从大到小递推，玩家选代价最低的合法方向，补块时遍历所有空格和两种数字。当总和超过 148 时，用 0 代替余下得分可以得到下界，用可证明的余分上限 4,194,304 代替它可以得到上界。

![棋盘总和上限从 16 提高到 148 时，上下界间距从约 419 万分缩小到约 0.001588 分](docs/gap.svg)

纵轴采用对数刻度。总和上限从 120 提高到 148 后，区间宽度从约 2.319 分缩小到 0.001588 分以内。图中标注经过四舍五入，严格比较使用[原始整数](results/bounds.csv)。

```sh
git clone https://github.com/quickquickcode/2048-low-score.git
cd 2048-low-score
python3 tests/interval.py summary       # 读取已发布的分子和分母
python3 tests/interval.py audit         # 检查 4 份运行记录和逐层计数
make verify-interval H=24 WORKERS=4    # 小规模交叉验证
make verify-interval H=74 WORKERS=4    # 完整复算，建议预留 7 GiB 内存
```

计算只需 C++17、Make 和 Python 3。无需训练、模型或 GPU。参数 H 表示棋盘总和的一半。[证明文档](BOUND.md)给出了尾部得分上限、舍入方向和整数范围。

### 为什么只需要存三层？

![从一个 4×4 棋盘得到两个半盘编号，再映射到三层滚动数组](docs/layers.svg)

图中棋盘总和为 32，位于第 16 层。补入 2 或 4 后只会进入第 17 或 18 层。算完第 16 层就能回收第 18 层的空间。每个槽位存一个 32 位整数，两个方向的界限分开计算。

[主求解器](src/interval.cpp) · [独立核验程序](tests/independent.cpp) · [Python 绘图源码](docs/draw.py) · [横幅生成提示词](docs/art-direction.md)

## 快速使用

仓库已包含编译好的 WebAssembly 引擎与权重。使用 Node.js 22 在仓库根目录即可离线运行，无需额外依赖。

```sh
node bench.cjs 1 73239465 new
node bench.cjs 512 73000000 new
node tests/test.cjs
```

也可以从 JavaScript 传入当前盘面。数组按行排列，空格为 0，其余元素是实际面值。

```js
const {createPlayer} = require("./index.cjs");
const move = createPlayer();
const dir = move([
  2, 4, 0, 0,
  0, 0, 0, 0,
  0, 0, 0, 0,
  0, 0, 0, 0
]);
console.log(dir); // 0 上，1 右，2 下，3 左。无合法走法返回 -1。
```

接口面向低分任务。内部每格使用 4 位编码，JS 接口拒绝总和达到 65,512 的高分残局，以免六次补块后可能产生无法编码的 65,536。

## 模型测试结果

[262,144 局逐局数据](results/heldout.csv.gz)使用种子 73000000 至 73262143。V2 均分 **77.6895**，均值的近似 95% 置信区间为 77.586 至 77.793。中位数 72，平均 28.80 步，205,654 局低于 100 分。最低的一局是[15 步、4 分](results/replay.md)。

| 同种子对照 | 局数 | V1 实际均分 | V2 实际均分 | V1 − V2 实际分差的 95% 区间 | 控制变量法估计 V1 − V2 |
|---|---:|---:|---:|---:|---:|
| [上述测试的前 8,192 局](results/pairs.csv) | 8,192 | 77.785 | 77.972 | −0.954 到 0.580 | 0.643 |
| [另一组独立开局](results/confirmation.csv) | 2,048 | 78.516 | 77.543 | −0.525 到 2.471 | 0.590 |

两组原始分差都不足以排除零。看到第一组原始结果后，我们增加了控制变量估计，以减少随机补块造成的分数波动，再用第二组种子独立复核。估计的均分降幅分别为 0.643 分和 0.590 分，配对近似 95% 区间分别为 [0.601, 0.684] 和 [0.526, 0.654]。估计值与实际游戏得分分列保存。统计区间基于样本标准误和正态近似。

<details>
<summary>如何用控制变量减少评测中的随机波动</summary>

[配对评测程序](tests/paired.cpp)为补块后的棋盘计算一个固定的估值函数 F。每次移动后，先确定所有空格补入 2 或 4 后的 F 值，按真实概率求均值。用实际落子后得到的 F 减去这个条件均值，得到一个给定历史后期望为零的随机量。初始两块也采用相同处理。对超过估值表范围的步骤不做校正。

从实际终局分中减去这些零均值项之和，就得到 CSV 的 `adjusted` 列。这里 F 来自固定的离线动态规划表，即使估值有误，只要条件均值按同一个 F 和真实落子分布计算，校正项的期望仍为零。评测代码不向策略提供 F、随机数或下一块的位置。实际模拟按固定伪随机流进行，同种子开局相同，走法分叉后同一随机数可能落在不同空格。

</details>

## 模型如何生成

1. **V1** 用四种六格图案、八种对称变换和全盘统计特征组成 67,141 个参数的价值函数。完成 400 万局 TD(0) 自我对弈，通过开发测试选取第 320 万局权重。推理时对补块位置与数值按概率加权，最多向前展开六次补块。
2. **V2** 以 V1 的估值作为截断边界，在总和不超过 96 的范围逆向求解。沿求解得到的策略从开局传播到达概率，丢弃到达概率小于 1.25 × 10⁻⁸ 的分支。为 2,533,314 个合并后、补块前的局面保留估值，键占 48 位，数值占 16 位，精度为 1/256 分。
3. 每步在查到的合法候选中最小化合并分加后续估值。若无候选命中，则使用 V1 的搜索。模型负载为 20,535,080 字节（19.58 MiB），包含稀疏表、TD 权重和计数。边界估值、剪枝与量化都会带来近似误差。上下界计算使用已证明的常数边界，完全不依赖训练权重。

## 重训与基准测试

```sh
# 查看已发布数据的统计量
python3 results/summarize.py
# 重跑 V2 全量测试，old 表示 V1，td 表示关闭搜索
CSV=holdout.csv node bench.cjs 262144 73000000 new
# C++17 和 make。默认用 4 个 CPU 线程，可调整 WORKERS。
make test
make verify LIMIT=48 WORKERS=4
# 从零重训，在 build/ 生成 td.bin、dense.bin 和 policy.bin
make fit WORKERS=4
# 使用上述稠密表计算控制变量，策略仍读取仓库内发布的权重
make build/paired
./build/paired build/dense.bin 4 73000000 8192 build/pairs.csv
./build/paired build/dense.bin 4 81000000 2048 build/confirmation.csv
```

上述训练和模型评测建议预留至少 3 GB 可用内存与 2 GB 临时磁盘空间。在小端机器上验证过，重新训练时浮点环境差异可能改变学习轨迹。`make fit` 不会覆盖发布文件。要改用重训权重，请将 `build/td.bin` 和 `build/policy.bin` 复制到 `models/`，再用 Zig 0.16.0 执行 `make export`。如有需要，可设置 `ZIG` 指向编译器。仅运行已发布的模型无需 Zig。

[MIT 许可](LICENSE)覆盖本仓库的实现和权重。仓库包含独立的求解器、命令行基准、验证程序和数据，未打包第三方游戏页面。
