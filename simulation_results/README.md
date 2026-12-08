# 仿真结果归档

本目录保存 2026-12-07 各设计阶段的精选结果和汇总。2026-12-08 补齐当前工作区可用的原始结果；完整导出保留工程根目录原有名称，精选目录继续作为便于阅读的索引。

**先看图：** [图表版首页](../README.md)按任务余量、选型、几何、电气工作区间和可信度组织阅读。新增的 8 张 CSV 图表与报告 CAD 图保存在 [figures/readme/](figures/readme/)，[figure_sources.json](figures/readme/figure_sources.json)记录各图来源及输入哈希；不覆盖原始 MATLAB 图片。[完整技术报告](../docs/source_reports/AERO2004_Propeller_Design_Report_CN.pdf)和[详细方法](../docs/design_notes.md)另行保留。

**适用范围更新：** 报告指出课程要求旋翼直径严格小于 230 mm，试验约束装置约 120 g，需核实实际移动质量。下列数值仍属于历史 620 g、230 mm 仿真基准；本次未重新求解合规尺寸或实际质量工况。

| 阶段 | 完整原始结果目录 | 文件数 / 原始 PNG | 结论 |
|---|---|---|---|
| [V1 摘要](V1_2000g/) | 当前工作区没有 V1 原始结果 | 仅已有摘要 | 人工演示极线，未通过 |
| [V2 精选](V2_2000g/) | [Results](../Results/) | 19 / 3 | XFOIL 未验证极线，未通过 |
| [V3 精选](V3_2000g/) | [Results_V3_20261207_163041_382](../Results_V3_20261207_163041_382/) | 28 / 4 | 150 组，未通过 |
| V4 首次运行 | [Results_V4_20261207_164332_606](../Results_V4_20261207_164332_606/) | 38 / 5 | 40 组，未通过，64/128 叶素检查未通过 |
| [V4 精选](V4_2000g/) | [Results_V4_20261207_164501_946](../Results_V4_20261207_164501_946/) | 38 / 5 | 153 组，未通过 |
| [620 g 任务精选](Mission_620g/) | [Results_620g_20261207_170703_445](../Results_620g_20261207_170703_445/) | 38 / 5 | 163 组，Candidate 122 数值筛选通过 |

共补齐 161 份原始输出，包括 22 张 MATLAB PNG、3 个 `search_state.mat`、完整候选排名、性能与敏感性表、几何和 CAD 截面。不同版本导出的文件种类不同，以各目录实存文件为准。

## 输入、代码和完整性

- [Airfoil_Data](../Airfoil_Data/)：21 组原始极线、2 份翼型坐标、42 份 XFOIL 命令文件和 42 份日志，共 107 份原始输入及运行记录。
- 根目录补齐 `Run_Design.m`、`Propeller_Design.m`、`Run_Design_V3.m`、`Propeller_Design_V3.m`、`Read_Xfoil_Polar.m`、`Run_XFOIL.m` 和两份早期中文说明；现有 V4、620 g 脚本保留。
- [Design_Config.example.m](../Design_Config.example.m)：当前本地参数的可移植示例，仅将机器专用 XFOIL 路径改为 `xfoil`。新克隆可复制为 `Design_Config.m` 并设置路径；已有本地配置保持原样。示例配置不代表 V1 人工演示阶段的原始配置。
- [full_archive_manifest.csv](full_archive_manifest.csv)：268 份原始结果和输入的相对路径、字节数及 SHA-256；Git 对这些文件关闭文本换行转换，保留原始字节。

5 个本地 ZIP 已逐文件核对，内容均与对应展开文件完全一致；V3 ZIP 额外捆绑的输入和脚本也与当前文件一致。因此完整内容以展开文件上传，ZIP 保留本地，避免重复存储。当前 `Results.zip` 实际对应 V2 的 `Results/`，与已有 V2 摘要一致；此前将其列为 V1 原始包的索引说明已更正。当前工作区未发现 V1 原始包或 `Results(1).zip`。

本次只归档现有文件，未重新运行 MATLAB/XFOIL。原始图片均通过 PNG 解码完整性检查；归档不改变各阶段原有的数值结论。无实测飞行、结构或热安全认证。V1 数据为人工演示，严禁用于实物性能论证。

## 原始 MATLAB 图片

以下为最新 620 g 任务直接导出的图片：

![620 g 原始桨叶几何](../Results_620g_20261207_170703_445/geometry.png)

![620 g 原始桨叶三维气动曲面](../Results_620g_20261207_170703_445/blade_3d.png)

![620 g 原始性能图](../Results_620g_20261207_170703_445/performance.png)

其余原始图片见表中各完整目录。

## 派生汇总与重绘图片

精选目录的 TXT/CSV 从原始导出中选取，换行符统一为 LF；`iteration_comparison.csv`、`blade_count_summary.csv` 为派生汇总，以下 SVG 由表格数据重绘。

![620 g 桨叶几何](figures/620g_blade_geometry.svg)

![电压与质量筛选](figures/voltage_mass_comparison.svg)

![桨叶数对比](figures/blade_count_comparison.svg)

620 g 任务的三种桨叶数都经过 32 叶素粗筛，但最终 128 叶素复核仅包含二叶桨。不能将粗筛通过率视为全局最优性证明。
