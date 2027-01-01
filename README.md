# 2048 Low Score

Play standard 4×4 2048 until no move is legal, minimizing the expected final score. The bundled player averaged **77.69** across 262,144 seeded games. Two independent dynamic programs give a lower bound of **77.56728** on the optimal expectation. The solver never observes the random stream. Run `node bench.cjs 1 73239465 new` to replay a 4-point finish.

这个 AI 的目标是以尽可能低的分数走到无路可走。每局从两个随机方块开始，每次合法移动后在均匀随机的空格补入 2 或 4，概率分别为 90% 和 10%。合并的得分等于新方块的面值。没有撤销、预知随机数、丢弃高分局或提前结束。

**标准规则下，长期期望分数无法压到 70 以下。** 即使只累计到棋盘数字总和超过 96 前的移动，同时允许玩家专门针对这个提前截止条件优化，仍可算出期望分数大于 77.56728。[下界推导与双重验证](BOUND.md)说明了递推、舍入与两种独立实现。这个下界不限制单局成绩，也没有证明当前策略全局最优。

## 快速使用

使用 Node.js 22，无需额外依赖。仓库内有编译好的 WebAssembly 引擎与权重，克隆后即可离线运行。

```sh
git clone https://github.com/quickquickcode/2048-low-score.git
cd 2048-low-score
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

## 测试结果

[262,144 局逐局数据](results/heldout.csv.gz)使用种子 73000000 至 73262143。V2 均分 **77.6895**，均值的近似 95% 置信区间为 77.586 至 77.793。中位数 72，平均 28.80 步，205,654 局低于 100 分。最低的一局是[15 步、4 分](results/replay.md)。

| 同种子对照 | 局数 | V1 实际均分 | V2 实际均分 | V1 − V2 实际分差的 95% 区间 | 控制变量法估计 V1 − V2 |
|---|---:|---:|---:|---:|---:|
| [上述测试的前 8,192 局](results/pairs.csv) | 8,192 | 77.785 | 77.972 | −0.954 到 0.580 | 0.643 |
| [另一组独立开局](results/confirmation.csv) | 2,048 | 78.516 | 77.543 | −0.525 到 2.471 | 0.590 |

两组原始分差都不足以排除零。看到第一组原始结果后，我们增加了控制变量估计，以减少随机补块造成的分数波动，再用第二组种子独立复核。估计的均分降幅分别为 0.643 分和 0.590 分，配对近似 95% 区间分别为 [0.601, 0.684] 和 [0.526, 0.654]。估计值与实际游戏得分分列保存。统计区间基于样本标准误和正态近似。

### 如何减少评测中的随机波动

[配对评测程序](tests/paired.cpp)为补块后的棋盘计算一个固定的估值函数 F。每次移动后，先确定所有空格补入 2 或 4 后的 F 值，按真实概率求均值。用实际落子后得到的 F 减去这个条件均值，得到一个给定历史后期望为零的随机量。初始两块也采用相同处理。对超过估值表范围的步骤不做校正。

从实际终局分中减去这些零均值项之和，就得到 CSV 的 `adjusted` 列。这里 F 来自固定的离线动态规划表，即使估值有误，只要条件均值按同一个 F 和真实落子分布计算，校正项的期望仍为零。评测代码不向策略提供 F、随机数或下一块的位置。实际模拟按固定伪随机流进行，同种子开局相同，走法分叉后同一随机数可能落在不同空格。

## 模型如何生成

1. **V1** 用四种六格图案、八种对称变换和全盘统计特征组成 67,141 个参数的价值函数。完成 400 万局 TD(0) 自我对弈，通过开发测试选取第 320 万局权重。推理时对补块位置与数值按概率加权，最多向前展开六次补块。
2. **V2** 以 V1 的估值作为截断边界，在总和不超过 96 的范围逆向求解。沿求解得到的策略从开局传播到达概率，丢弃到达概率小于 1.25 × 10⁻⁸ 的分支。为 2,533,314 个合并后、补块前的局面保留估值，键占 48 位，数值占 16 位，精度为 1/256 分。
3. 每步在查到的合法候选中最小化合并分加后续估值。若无候选命中，则使用 V1 的搜索。模型负载为 20,535,080 字节（19.58 MiB），包含稀疏表、TD 权重和计数。边界估值、剪枝与量化都会带来近似误差。计算下界的程序单独使用零边界，完全不依赖训练权重。

## 复现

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

训练和验证建议预留至少 3 GB 可用内存与 2 GB 临时磁盘空间。在小端机器上验证过，重新训练时浮点环境差异可能改变学习轨迹。`make fit` 不会覆盖发布文件。要改用重训权重，请将 `build/td.bin` 和 `build/policy.bin` 复制到 `models/`，再用 Zig 0.16.0 执行 `make export`。如有需要，可设置 `ZIG` 指向编译器。仅运行已发布的模型无需 Zig。

[MIT 许可](LICENSE)覆盖本仓库的实现和权重。仓库包含独立的求解器、命令行基准、验证程序和数据，未打包第三方游戏页面。
