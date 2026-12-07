# 仿真结果归档

本目录保存 2026-12-07 五个设计阶段的精选结果。各阶段相互独立，不覆盖本地自动生成结果。

| 阶段 | 原始结果包 | 结论 |
|---|---|---|
| [V1](V1_2000g/) | Results.zip | 人工演示极线，未通过 |
| [V2](V2_2000g/) | Results(1).zip | XFOIL 未验证极线，未通过 |
| [V3](V3_2000g/) | Results_V3_20261207_163041_382.zip | 150 组，未通过 |
| [V4](V4_2000g/) | Results_V4_20261207_164501_946.zip | 153 组，未通过 |
| [620 g 任务](Mission_620g/) | Results_620g_20261207_170703_445.zip | 163 组，Candidate 122 数值筛选通过 |

TXT/CSV 为从原始导出中选取的文本数据（换行符统一为 LF）；iteration_comparison.csv、blade_count_summary.csv 为派生汇总，SVG 由表格数据重绘，不是原始 MATLAB PNG。原始极线、完整候选表、MAT、原始 PNG 及 CAD 截面不在本次精选提交内，可按需另行同步完整结果。无实测飞行、结构或热安全认证。V1 的数据为人工演示，严禁用于实物性能论证。

## 关键图片

![620 g 桨叶几何](figures/620g_blade_geometry.svg)

![电压与质量筛选](figures/voltage_mass_comparison.svg)

![桨叶数对比](figures/blade_count_comparison.svg)

620 g 任务的三种桨叶数都经过 32 叶素粗筛，但最终 128 叶素复核仅包含二叶桨。不能将粗筛通过率视为全局最优性证明。
