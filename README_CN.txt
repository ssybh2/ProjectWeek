230 mm 双涵道桨叶初步设计工具 / MATLAB R2019b 或更新版本
=========================================================
第一步（无需额外工具箱）
1. 解压整个文件夹，不要只复制单个 .m 文件。
2. 在 MATLAB 中打开 Run_Design.m，点击 Run。也可在当前文件夹运行 Run_Design。
3. 查看 Command Window 和 Results/summary.txt。首次运行允许使用人工构造的 NACA4412 演示极曲线；它不是 XFOIL 或实验结果。
4. 修改 Design_Config.m 后重新运行。设计目标为 2 kg、2 个涵道、直径 230 mm、单涵道 9.80665 N 悬停 / 12.2583 N 短时目标。

第二步（获得实际翼型数值计算）
1. 下载 XFOIL：https://web.mit.edu/drela/Public/web/xfoil/
2. 在 Design_Config.m 设置 p.xfoilExe，例如 'C:\Tools\xfoil.exe' 或 'xfoil'（如果已加入 PATH）。
3. NACA4412 无需坐标文件。E387 和 SD7037 从 https://m-selig.ae.illinois.edu/ads/coord_database.html 下载 Selig 格式的坐标，分别存为 Airfoil_Data/E387.dat 与 Airfoil_Data/SD7037.dat。
4. 运行 Run_XFOIL.m。会对每个翼型扫描 6 个 Re，迎角 -8 到 15 度（间隔 0.5 度）；负、正迎角分别从 0 度启动。检查日志和收敛缺口。XFOIL 本体未捆绑。
5. 将 p.useSurrogate=false，运行 Run_Design.m。没有足够数据的翼型会被跳过，最终叶素超出数据范围或跨越大缺口会判为不合格。

输出
candidate_rankings.csv : 所有候选桨叶的排序与悬停/峰值筛选状态（1=模型筛选通过，不是实机通过）。
summary.txt : 最优排序候选及是否同时通过筛选。若没有通过，则仍导出最接近方案用于研究，不代表可制造。
blade_geometry.csv : 半径/弦长/局部安装角，供 Inventor Loft 参考。
CAD_Sections/section_*.csv : 每个翼型截面的三维点坐标（mm）。X 径向，Y 弦向，Z 轴向，绕四分之一弦长旋转；仅供几何研究，需确认旋转方向、镜像、连接以及桨毂。非 IPT/STEP；无结构设计。
hover_sections.csv : 各叶素 Re、迎角、CL/CD、求解有效性。
performance_map.csv : 推力、转矩、功率、电流、占空比随 RPM 变化；无效/超限点标记，不代表可达到的工作点。
duct_sensitivity.csv : 对同一几何比较假设涵道增益 1、1.25、1.5、2，而非预测实际涵道增益。
geometry.png, performance.png, polars.png : 图形。

模型与限制
* 原始资料：Information of Motor Battery ESC and Payload Weights(2).pdf，第1-2页。980 KV，0.123 ohm，0.7 A@10 V，3S 11.1 V，ESC 20 A，电机 20 A/30s；9450 开放桨记录 720 gf / 10.2 A / 113 W，满油门温度 112 C。资料无 RPM/转矩，不能用于完整标定。
* p.I_cont=10 A 只是临时筛选阈值（不是安全的持续额定值，原始温度已很高）；p.I_short=20 A 仅短时规格。需实测更低的持续电流边界。p.V 为假设的负载端电压，需验证电池压降。
* 电机采用等效直流模型：Kt=60/(2*pi*KV)，Im=Q/Kt+I0，Vm=RPM/KV+Rm*Im，duty=Vm/V，Pbus=Vm*Im/etaESC。Rm 的线间/相电阻定义、KV 与等效电流约定、I0 随转速变化均未校准；Im 不是精确 BLDC 相电流，Ibus 才是估计的电池支路电流。两者都用于保守筛选。duty>1 的计算点是不可实现的负载需求。
* 叶素动量模型按环带计算，轴向动量使用 k=总推力/转子推力的理想化插值，k=1 对应开放桨，k=2 对应理想等截面涵道；默认 1.25 是假设，不是实测。采用开放桨 Prandtl 损失及近似尾流旋转，未解涵道形状、间隙、扩压损失、双涵道干扰、支撑阻塞。没有 CFD 或风洞验证。
* 有限参数网格搜索 (B, chordScale, designRPM, designAlpha)，不是全局最优证明。扭转由初始入流估计构造，BEM 求实际入流。目标点搜索假设局部推力随转速单调。没有热模型、结构应力、疲劳、振动、桨尖间隙或飞控验证。
* 真正的下一步：用 9045/接近230 mm商业桨在有防护的推力台采集 RPM、电压、电流、推力、转矩与温度，再安装涵道测量系统总推力，校准模型。没有安全校核前不得制造后直接高速试转或飞行。
* 参考：MIT XFOIL/QPROP；Aerospace 2015, 2(4), 555, https://doi.org/10.3390/aerospace2040555 （涵道动量理论背景）。
* 软件验证：交付环境没有 MATLAB、Octave、XFOIL 可执行文件，因此未能运行原生 MATLAB 或 XFOIL；请在本机执行，发现报错保留完整报错信息。演示结果不能引用为真实设计性能。
