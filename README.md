# ProjectWeek｜双涵道螺旋桨：从任务到数值方案

使用 MATLAB、XFOIL、叶素动量理论（BEMT）和电机模型，研究双涵道飞行器的桨叶几何、动力匹配与悬停能耗。

**当前研究基准：SD7037 二叶桨 Candidate 122，在 620 g、120 s、假设负载电压 10.5 V 的条件下通过数值任务筛选。**

> **先看适用范围。** 2026-12-08 技术报告指出：课程要求旋翼直径**严格小于 230 mm**，试验约束装置约 120 g，需核实实际随系统运动的质量。现有 **620 g、230 mm 是历史仿真基准**，尚不是满足尺寸、真实载荷和实验验证要求的最终方案。报告记录既有 CAD 旋转包络约 230.93 mm，本次未重新测量 STEP。

[中文技术报告 PDF](docs/source_reports/AERO2004_Propeller_Design_Report_CN.pdf) · [详细方法、公式与历史记录](docs/design_notes.md) · [全部结果归档](simulation_results/README.md)

## 先看这六个数字

| 项目 | 当前数值预测 | 对应含义 |
|---|---:|---|
| 任务质量 / 时间 | 620 g / 120 s | 质量是假设，含 200 g 任务载荷；装置移动质量待核实 |
| 单涵道悬停目标 | 3.040 N | 双涵道分担重量 |
| 单电机悬停输入功率 | **29.138 W** | Candidate 122，128 叶素复核 |
| 悬停转速 | **5207 RPM** | 与生成几何的设计转速 6500 RPM 不同 |
| 两分钟整机耗电 | **200.9 mAh** | 10.5 V，双电机 + 总计 5 W 辅助负载 |
| 预算占用 | **11.4% 的可用容量** | 可用预算 1760 mAh，为标称 2200 mAh 的 80% |

数据以 [finalists_128.csv](Results_620g_20261207_170703_445/finalists_128.csv) 和 [performance_map.csv](Results_620g_20261207_170703_445/performance_map.csv) 为准。以上是条件明确的数值预测，尚无实测推力、放电或温升验证。

## 哪些 results 最重要？

最新结果目录是 [Results_620g_20261207_170703_445](Results_620g_20261207_170703_445/)。先看下面的图，再按需要打开对应原始文件。

| 阅读优先级 | 想回答的问题 | 关键原始文件 | 直观展示 |
|---|---|---|---|
| **必看 1** | 是否通过当前任务筛选？ | [summary.txt](Results_620g_20261207_170703_445/summary.txt)、[finalists_128.csv](Results_620g_20261207_170703_445/finalists_128.csv) | 下方任务余量与选型图 |
| **必看 2** | 悬停点的推力、功耗和电气条件是否同时有效？ | [performance_map.csv](Results_620g_20261207_170703_445/performance_map.csv) | 推力 / 电流 / 电压需求图 |
| **必看 3** | 最终桨叶的弦长和扭转是什么？ | [blade_geometry.csv](Results_620g_20261207_170703_445/blade_geometry.csv)、[control_points.csv](Results_620g_20261207_170703_445/control_points.csv) | 几何分布与报告 CAD 图 |
| **复核 1** | 对电压、涵道假设是否敏感？ | [voltage_mass_sensitivity.csv](Results_620g_20261207_170703_445/voltage_mass_sensitivity.csv)、[duct_sensitivity.csv](Results_620g_20261207_170703_445/duct_sensitivity.csv) | 敏感性图 |
| **复核 2** | 叶素分辨率是否足够？ | [mesh_convergence.csv](Results_620g_20261207_170703_445/mesh_convergence.csv) | 32 / 64 / 128 叶素对比 |
| **追溯 / 建模** | 搜索过哪些方案？几何如何恢复？ | [candidate_rankings.csv](Results_620g_20261207_170703_445/candidate_rankings.csv)、[search_state.mat](Results_620g_20261207_170703_445/search_state.mat)、[CAD_Sections/](Results_620g_20261207_170703_445/CAD_Sections/) | 搜索统计、MAT 参数及 20 个截面 |

`candidate_rankings.csv` 是 **32 叶素粗筛**，`finalists_128.csv` 是 **128 叶素复核**；选型优先看后者。`search_state.mat` 用于恢复搜索变量，不适合直接当作结果总览。

## 1. 当前任务的推力和电量余量

![620 g 任务的推力目标、有效采样包络与两分钟电量预算](simulation_results/figures/readme/01_mission_summary.png)

**读图结论：** 在当前假设下，10.5 V 的持续 / 短时最大有效采样推力约为 7.253 / 9.182 N 每涵道；两分钟预计消耗 200.9 mAh，低于 1760 mAh 可用预算。

推力包络是有效转速样本的最大值，不能证明所有中间转速都可达，也不是实物推力保证。电量预算假设电压、功耗恒定；不能将理想换算的续航当作实测续航。

## 2. 为什么选 Candidate 122？

![不同桨叶数的粗筛通过数量，以及 Candidate 119、122、126 的精细复核](simulation_results/figures/readme/02_candidate_selection.png)

- **119：排除。** 粗筛约 28.66 W，但 128 叶素下找不到满足判据的近目标持续悬停点；NaN 表示无有效点，不能画成 0 W。
- **122：当前选中。** 精细复核通过，单电机低电压悬停功率 29.138 W，低电压综合质量筛选上限 1.479 kg。
- **126：通过的备选。** 功耗 29.433 W，低电压综合质量筛选上限 1.417 kg。

数据：[完整粗筛](Results_620g_20261207_170703_445/candidate_rankings.csv) · [128 叶素复核](Results_620g_20261207_170703_445/finalists_128.csv)。最终精细候选均为二叶桨，三、四叶桨尚未获得同等精度对比；本次有限搜索不保证全局最优。

## 3. 桨叶长什么样，建模该用什么？

![Candidate 122 的实际导出弦长与安装角分布](simulation_results/figures/readme/03_blade_geometry.png)

最大导出截面弦长约 **41.98 mm**，桨尖弦长 **14 mm**；6 个控制点决定径向弦长与安装角。安装角 β 与实际迎角 α 不同。

![技术报告中 Candidate 122 的完整桨毂概念模型](simulation_results/figures/readme/candidate122_cad_report.png)

上图直接提取自[报告图 9，正文第 7 页 / PDF 第 8 页](docs/source_reports/AERO2004_Propeller_Design_Report_CN.pdf#page=8)，是既有 STEP 概念实体的渲染，**不是本次新生成或复核尺寸的 CAD 模型**。STEP 文件未包含在当前结果归档中。

- 看几何尺寸：[blade_geometry.csv](Results_620g_20261207_170703_445/blade_geometry.csv) 与 [control_points.csv](Results_620g_20261207_170703_445/control_points.csv)。
- 做概念放样：[CAD_Sections/](Results_620g_20261207_170703_445/CAD_Sections/) 的 20 个截面；[原始 MATLAB 气动曲面图](Results_620g_20261207_170703_445/blade_3d.png) 可辅助核对。
- 下一次几何迭代应先确保**实际旋转包络严格小于 230 mm**，再复核真实质量工况、安装与结构。历史导出不能直接作为制造定型图。

## 4. 29.14 W 的悬停点是否真的可由电机达到？

![Candidate 122 的有效推力区间、电机与母线电流，以及电压需求比](simulation_results/figures/readme/04_operating_envelope.png)

**读图结论：** 11.1 V、128 叶素下，5207 RPM 对应推力约 3.041 N、功率 29.138 W；电机等效电流约 4.744 A、母线电流约 2.625 A，所需电压约为 11.1 V 的 53.12%。

灰线只表示气动有效，蓝线还需通过短时电气筛选，绿线还需通过持续筛选。断线表示无有效样本或未通过约束，不能补成零或跨缺口连线。10 A / 20 A 是模型筛选阈值；电压需求比不是实测油门。

原始数据：[performance_map.csv](Results_620g_20261207_170703_445/performance_map.csv)。

## 5. 为什么从 2000 g 改为 620 g？

![五阶段预测悬停功率与任务质量变化](simulation_results/figures/readme/05_design_iterations.png)

V1–V4 按 2000 g 设计，现有动力系统的电压与持续电流约束成为主要瓶颈。重新审视质量预算、改为轻载任务并重新优化后，单电机预测悬停功耗由约 144.46 W 降至 29.14 W。

**这约 79.8% 的变化主要来自质量与工作点改变，不能解释为桨叶气动效率提升 79.8%。** V1 还是人工演示数据。数据与各版本摘要见[迭代汇总](simulation_results/iteration_comparison.csv)和[归档索引](simulation_results/README.md)。

## 6. 结果对假设有多敏感？

![电压与综合质量筛选上限，以及涵道推力比与悬停功耗的关系](simulation_results/figures/readme/06_sensitivity.png)

- 10.5 V 下，当前桨叶的综合质量筛选上限约 1.479 kg；9.9 V 下约 1.351 kg。它是模型采样包络，**不是安全起飞质量，也不保证所有较轻质量都有有效悬停点**。
- 同一几何、64 叶素下，假设 kD 从 1.0 到 2.0，预测悬停功率约从 31.53 W 变为 25.79 W。kD=1.0 不是实际无涵道测试；真实涵道增益仍需校准。

数据：[电压敏感性](Results_620g_20261207_170703_445/voltage_mass_sensitivity.csv) · [涵道敏感性](Results_620g_20261207_170703_445/duct_sensitivity.csv)。

<details>
<summary><strong>展开复核：叶素分辨率与翼型极线</strong></summary>

### 32 / 64 / 128 叶素

![各项推力包络及悬停功率相对 128 叶素的变化](simulation_results/figures/readme/07_mesh_convergence.png)

64 至 128 叶素的四项推力包络最大变化约 **0.059%**，通过代码设置的 3% 判据。这说明当前径向离散变化较小，不能证明物理模型误差同样小。数据：[mesh_convergence.csv](Results_620g_20261207_170703_445/mesh_convergence.csv)。

### 同一雷诺数下的翼型比较

![Re 为 50000 的三翼型原始 XFOIL 极线及升阻比](simulation_results/figures/readme/08_airfoil_polars.png)

图示只取 Re=50000；完整输入含三翼型、21 组极线、949 个导出点。迎角间隔超过 1° 的数据段断开。极线用于整个旋翼与电机模型，不能只凭最高 CL/CD 选定翼型。数据：[Airfoil_Data/](Airfoil_Data/)；覆盖统计：[polar_coverage.csv](Results_620g_20261207_170703_445/polar_coverage.csv)。

</details>

## 后续优先完成什么？

1. **尺寸与质量合规：** 按严格小于 230 mm 的实际旋转包络重新设计，称量整机，并确认约 120 g 试验约束装置中实际随系统运动的部分。按真实移动质量重算任务工作点。
2. **模型标定：** 用有防护的推力台测量转速、推力、转矩、负载电压、电流和 120 s 温升，校准电机与涵道假设。
3. **工程实现：** 核查桨毂安装、材料、强度和动平衡，再决定制造与后续受控试验。

这些要求来自[最新报告正文第 1、7、9 页](docs/source_reports/AERO2004_Propeller_Design_Report_CN.pdf)。本次更新只整理和可视化现有导出，未重新运行 MATLAB/XFOIL，也未重新计算合规尺寸或新增质量工况。

## 获取数据与更新图表

- [全部原始结果、MATLAB 图片与阶段索引](simulation_results/README.md)
- [详细设计方法、公式、约束和 MATLAB 运行说明](docs/design_notes.md)
- [2026-12-08 中文技术报告原文件](docs/source_reports/AERO2004_Propeller_Design_Report_CN.pdf)
- [原始数据 SHA-256 清单](simulation_results/full_archive_manifest.csv) · [各新图的数据来源、哈希及派生指标](simulation_results/figures/readme/figure_sources.json)

GitHub 首页直接展示 PNG，CSV 保留为可下载、可核查的原始数值。图表由[脚本](tools/render_readme_figures.py)生成；更新 CSV 后，运行脚本并提交生成的 PNG 即可：

```powershell
python -m pip install -r tools/requirements-visuals.txt
python tools/render_readme_figures.py
```

需安装中文字体（Windows 可用微软雅黑，其他系统可用 Noto Sans CJK SC）。脚本只读取归档数据，不会运行优化器或修改原始结果。

报告原文件保留其发布时的结果包命名和归档状态；仓库中的实际文件对应关系、V1 原始包缺失情况及后补的极线日志，以[归档索引](simulation_results/README.md)为准。
