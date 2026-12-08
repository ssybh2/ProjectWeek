MATLAB 双涵道桨叶 V3 更新包（仅仿真筛选）

安装：将 Run_Design_V3.m 与 Propeller_Design_V3.m 放到现有工程根目录，与 Design_Config.m 同级。
不覆盖任何原来的文件。保留 Airfoil_Data、Results、Read_Xfoil_Polar.m 和 Design_Config.m。
在 MATLAB 当前文件夹设为工程根目录后，执行 Run_Design_V3。
默认读取现有 XFOIL polar；没有可用 polar 时停止，不使用合成模型。无需重新运行 XFOIL。
每种翼型/叶数从 V2 排名取一个种子（最多9组），默认精细搜索排名前三的种子，每组2轮，每轮对12个独立控制变量分别正负扰动。
几何约束失败的试探不进入气动计算。默认最多153组实际计算（9+3*2*12*2），实际可能更少。
可在 Run_Design_V3.m 调整 p.v3Seeds（最多9），或增加步长数组；弦长步长与角度步长数组长度应一致。
每轮独立改变6个弦长偏移和6个角度偏移，并使用PCHIP光滑插值。保留原有电机与涵道模型和当前设计配置。
采用局部约束搜索，不保证全局最优；原 BEM 方程、近似电机参数、涵道增益、XFOIL 数据均未物理验证。
20A为短时上限；10A仅为暂定持续筛选阈值。无热或结构验证，不可用于直接制造或飞行。

输出：新建带时间戳的 Results_V3_... 文件夹，并自动生成同名ZIP（包含现有气动数据与源代码）。旧Results不变。
summary.txt：筛选结论和最终候选工作点。
candidate_rankings.csv：计算过的候选、独立控制点偏移、约束、失败原因和得分。
control_points.csv / blade_geometry.csv：控制点及 CAD 站位数据。
hover_sections.csv / peak_sections.csv：叶素诊断。ReOK为总体Re范围；PolarGapOK仅检查范围内的插值覆盖；范围外另见ReOK。SolverOK为根残差及端点括根，ForceOK为力方向检查。并非物理正确性的证明。
polar_coverage.csv：各可用polar数据行数与迎角覆盖/缺口；不等于XFOIL独立验证。
performance_map.csv：理论工作点及持续/短时筛选标志。单涵道推力，非两个涵道总推力。
voltage_mass_sensitivity.csv：固定几何下电压敏感性、样本网格内最大通过筛选推力及支持质量。NaN表示未找到有效通过的样本，不是零推力。不是安全起飞质量。电压为假设负载电压。
duct_sensitivity.csv：固定几何下假设涵道增益变化；不能作为实测收益。
CAD_Sections 和 blade_3d.png：仅为气动表面研究。无桨毂、桨根结构、材料、强度及桨尖旋转包络校核。
geometry.png / performance.png / voltage_mass.png：几何、可达工作点及质量敏感性。

验证：在生成环境中已检查文件结构、数据接口、输出列和原始V2结果，未安装MATLAB，尚未执行MATLAB原生运行测试。
