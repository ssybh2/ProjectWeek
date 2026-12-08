"""Render the GitHub README figures from archived CSV data; never rerun MATLAB.

Run from any directory: python tools/render_readme_figures.py
Dependencies: matplotlib, numpy. A Chinese font is required for the labels.
"""

from __future__ import annotations

import csv
import hashlib
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import numpy as np


ROOT = Path(__file__).resolve().parents[1]
RUN = "Results_620g_20261207_170703_445"
RAW = ROOT / RUN
OUT = ROOT / "simulation_results/figures/readme"
BLUE, TEAL, ORANGE = "#2865a3", "#087f8c", "#d77a22"
GRAY, LIGHT, INK, RED = "#8595a6", "#e5ebf1", "#172b45", "#b64c45"
G, MASS, DURATION, AUX, CAPACITY, USABLE = 9.80665, 0.620, 120, 5, 2200, 1760
SOURCES: dict[str, dict] = {}


def read_csv(path: Path) -> list[dict]:
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def column(rows: list[dict], key: str) -> np.ndarray:
    return np.array([float(row[key]) for row in rows])


def digest(path: Path) -> dict:
    data = path.read_bytes()
    return {"path": path.relative_to(ROOT).as_posix(), "sha256": hashlib.sha256(data).hexdigest()}


def configure() -> None:
    available = {font.name for font in font_manager.fontManager.ttflist}
    fonts = [name for name in ("Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "PingFang SC") if name in available]
    if not fonts:
        raise RuntimeError("Install a Chinese font: Microsoft YaHei, Noto Sans CJK SC, SimHei or PingFang SC.")
    plt.rcParams.update({
        "font.family": "sans-serif", "font.sans-serif": fonts + ["DejaVu Sans"],
        "font.size": 13, "axes.titlesize": 14, "axes.titleweight": "bold",
        "axes.labelsize": 13, "axes.labelcolor": INK, "text.color": INK,
        "xtick.color": INK, "ytick.color": INK, "axes.edgecolor": "#cbd5e1",
        "axes.spines.top": False, "axes.spines.right": False,
        "axes.unicode_minus": False, "grid.color": LIGHT, "grid.linewidth": 0.7,
        "figure.facecolor": "white", "axes.facecolor": "white", "savefig.facecolor": "white",
        "legend.frameon": False, "legend.fontsize": 10,
    })
    OUT.mkdir(parents=True, exist_ok=True)


def finish(fig, name: str, title: str, subtitle: str, inputs: list[Path], note: str, *, metrics=None) -> None:
    fig.suptitle(title, x=0.07, y=0.98, ha="left", fontsize=20, fontweight="bold", color=INK)
    fig.text(0.07, 0.905, subtitle, fontsize=12, color="#52647a")
    fig.text(0.07, 0.05, note, fontsize=11, color="#52647a", va="bottom", linespacing=1.6)
    fig.savefig(OUT / name, dpi=165, metadata={"Software": "ProjectWeek CSV visualisation"})
    plt.close(fig)
    SOURCES[name] = {"title": title, "inputs": [digest(p) for p in inputs], "note": note}
    if metrics is not None:
        SOURCES[name]["derived_metrics"] = metrics


def finalists():
    rows = read_csv(RAW / "finalists_128.csv")
    valid = [r for r in rows if int(r["RobustPass"]) and np.isfinite(float(r["LowHover_W"]))]
    return rows, min(valid, key=lambda r: float(r["LowHover_W"]))


def mission_summary() -> None:
    _, chosen = finalists()
    power, charge = float(chosen["LowHover_W"]), float(chosen["MissionUsed_mAh"])
    computed = (2 * power + AUX) / 10.5 * DURATION / 3600 * 1000
    assert abs(computed - charge) < 1e-8
    fig, axes = plt.subplots(1, 2, figsize=(13.6, 5.9))
    fig.subplots_adjust(left=0.13, right=0.97, bottom=0.23, top=0.77, wspace=0.45)
    ax = axes[0]
    values = [MASS * G / 2, MASS * G / 2 * 1.25, float(chosen["LowCont_N"]), float(chosen["LowShort_N"])]
    labels = ["悬停目标", "短时目标 ×1.25", "持续有效采样", "短时有效采样"]
    bars = ax.barh(labels, values, color=[GRAY, GRAY, TEAL, BLUE], height=0.57)
    ax.invert_yaxis(); ax.set_xlim(0, 11); ax.set_xlabel("单涵道推力 / N")
    ax.set_title("推力需求与采样包络"); ax.grid(axis="x"); ax.set_axisbelow(True)
    for bar, value in zip(bars, values):
        ax.text(value + 0.13, bar.get_y() + bar.get_height() / 2, f"{value:.3f}", va="center", fontsize=11)
    ax = axes[1]
    pieces = [charge, USABLE - charge, CAPACITY - USABLE]
    labels = [f"120 s 消耗  {charge:.1f} mAh", f"剩余可用  {USABLE-charge:.1f} mAh", "预留 20%  440 mAh"]
    start = 0
    for value, color, label in zip(pieces, [TEAL, LIGHT, GRAY], labels):
        ax.barh([0], [value], left=start, height=0.45, color=color, label=label)
        start += value
    ax.axvline(USABLE, color=ORANGE, ls="--", lw=1.5)
    ax.text(USABLE, 0.39, "可用预算 1760 mAh", ha="center", fontsize=10, color=ORANGE)
    ax.text(charge / 2, -0.37, f"占可用预算 {charge/USABLE:.1%}", ha="left", color=TEAL, fontsize=11)
    ax.set_xlim(0, 2300); ax.set_ylim(-0.8, 0.8); ax.set_yticks([])
    ax.set_xlabel("电池电量 / mAh"); ax.set_title("两分钟任务电量预算")
    ax.text(0.02, 0.04, f"任务消耗 {charge:.1f} mAh · 剩余可用 {USABLE-charge:.1f} mAh\n深灰色为预留容量 440 mAh", transform=ax.transAxes, fontsize=10, linespacing=1.6)
    finish(fig, "01_mission_summary.png", "620 g 基准：两分钟任务的数值余量", "Candidate 122 · SD7037 二叶桨 · 10.5 V · 128 叶素 · 假设 kD = 1.25、辅助设备 5 W",
           [RAW / "finalists_128.csv"], "左图为有效转速的采样包络，不能视为实测保证或连续可达区间。右图假设电压与功耗恒定。\n620 g 尚需核实移动装置质量；230 mm 历史几何需按课程直径要求修正。",
           metrics={"selected_id": int(chosen["ID"]), "hover_W_per_motor": power, "mission_mAh": charge, "usable_fraction": charge/USABLE})


def selection() -> None:
    coarse = read_csv(RAW / "candidate_rankings.csv")
    final, chosen = finalists()
    totals = [sum(int(r["Blades"]) == b for r in coarse) for b in [2, 3, 4]]
    passing = [sum(int(r["Blades"]) == b and int(r["RobustPass"]) for r in coarse) for b in [2, 3, 4]]
    assert totals == [66, 60, 37] and passing == [38, 19, 3]
    fig, axes = plt.subplots(1, 2, figsize=(13.6, 6.2))
    fig.subplots_adjust(left=0.07, right=0.97, top=0.77, bottom=0.23, wspace=0.30)
    ax = axes[0]; x=np.arange(3)
    ax.bar(x, passing, color=TEAL, label="通过双电压粗筛")
    ax.bar(x, np.array(totals)-passing, bottom=passing, color=LIGHT, label="未通过")
    for i, (total, count) in enumerate(zip(totals, passing)):
        ax.text(i, total+2, f"{count}/{total} · {count/total:.1%}", ha="center", fontsize=11)
    ax.set_xticks(x, ["二叶", "三叶", "四叶"]); ax.set_ylim(0, 82)
    ax.set_ylabel("候选数量"); ax.set_title("32 叶素粗筛：163 组候选")
    ax.legend(loc="upper right"); ax.grid(axis="y"); ax.set_axisbelow(True)
    ax = axes[1]
    for i, row in enumerate(sorted(final,key=lambda r:int(r["ID"]))):
        value=float(row["LowHover_W"])
        if np.isfinite(value):
            color = TEAL if row["ID"] == chosen["ID"] else BLUE
            ax.bar(i, value, color=color, width=0.60)
            ax.text(i, value+0.8, f"{value:.3f} W", ha="center", fontweight="bold")
            ax.text(i, 2, "当前选中" if row["ID"]==chosen["ID"] else "通过", ha="center", color="white")
        else:
            ax.text(i, 16, "无有效悬停点\n已排除\n（NaN 不是 0 W）", ha="center", va="center", color=RED, fontsize=11)
    ax.set_xticks([0,1,2],["119", "122", "126"]); ax.set_xlim(-0.7,2.7); ax.set_ylim(0,38)
    ax.set_xlabel("Candidate ID"); ax.set_ylabel("单电机低电压悬停功率 / W")
    ax.set_title("128 叶素复核：以精细结果选型"); ax.grid(axis="y"); ax.set_axisbelow(True)
    finish(fig,"02_candidate_selection.png","为什么选择 122，而不是粗筛功耗最低的 119？","粗筛用于探索；最终选择使用 128 叶素的任务可行性与悬停功耗",
           [RAW/"candidate_rankings.csv",RAW/"finalists_128.csv"],"119 在粗筛时约 28.66 W，但精细复核未找到有效近目标持续悬停点。\n最终 128 叶素候选均为二叶桨；三、四叶桨尚未获得同等精度比较，不能据此断言二叶始终最优。")


def geometry() -> None:
    geo=read_csv(RAW/"blade_geometry.csv"); ctl=read_csv(RAW/"control_points.csv")
    fig,axes=plt.subplots(1,2,figsize=(13.6,5.6))
    fig.subplots_adjust(left=0.075,right=0.97,top=0.77,bottom=0.23,wspace=0.27)
    for ax,key,title,ylabel,color in zip(axes,["Chord_mm","BladeAngle_deg"],["弦长：控制径向载荷与雷诺数","安装角：随半径变化的扭转"],["弦长 / mm","安装角 / °"],[BLUE,ORANGE]):
        ax.plot(column(geo,"Radius_mm"),column(geo,key),color=color,lw=2.5,label="20 个导出截面")
        ax.scatter(column(ctl,"Radius_mm"),column(ctl,key),s=42,facecolor="white",edgecolor=color,lw=1.7,zorder=3,label="6 个控制点")
        ax.set_xlabel("半径 / mm");ax.set_ylabel(ylabel);ax.set_title(title);ax.grid();ax.legend()
    i=int(np.argmax(column(geo,"Chord_mm")))
    axes[0].annotate(f"最大导出弦长 {float(geo[i]['Chord_mm']):.2f} mm",(float(geo[i]["Radius_mm"]),float(geo[i]["Chord_mm"])),xytext=(60,46),arrowprops={"arrowstyle":"-","color":GRAY},fontsize=10)
    axes[0].set_ylim(10,50)
    finish(fig,"03_blade_geometry.png","Candidate 122 的几何应看什么？","SD7037 · 20–115 mm 有效半径 · 曲线来自导出截面，并非额外插值的制造几何",
           [RAW/"blade_geometry.csv",RAW/"control_points.csv"],"安装角 β 不等于实际迎角 α；设计转速 6500 RPM 不等于预测悬停转速 5207 RPM。\n这是历史 230 mm 仿真基准。实际旋转包络、桨毂安装与结构强度仍需独立检查。")


def operating_envelope() -> None:
    rows=read_csv(RAW/"performance_map.csv");_,chosen=finalists()
    rpm=column(rows,"RPM");thrust=column(rows,"TotalThrust_N")
    valid=column(rows,"ModelValid")==1
    continuous=valid & (column(rows,"WithinContinuousScreen")==1)
    short=valid & (column(rows,"WithinShortScreen")==1)
    hover_idx=int(np.argmin(abs(rpm-float(chosen["HoverRPM"]))))
    assert continuous[hover_idx]
    fig=plt.figure(figsize=(13.6,9.0));gs=fig.add_gridspec(2,2)
    a=fig.add_subplot(gs[0,:]);b=fig.add_subplot(gs[1,0]);c=fig.add_subplot(gs[1,1])
    fig.subplots_adjust(left=0.075,right=0.97,top=0.84,bottom=0.15,hspace=0.55,wspace=0.27)
    for mask,color,label,lw in [(valid,GRAY,"气动有效采样",1.2),(short,BLUE,"通过短时电气筛选",2.4),(continuous,TEAL,"通过持续电气筛选",3.4)]:
        a.plot(rpm,np.where(mask,thrust,np.nan),color=color,lw=lw,label=label)
    a.axhline(MASS*G/2,color=ORANGE,ls="--",label="悬停目标 3.040 N")
    a.axhline(MASS*G/2*1.25,color=RED,ls=":",label="短时目标 3.800 N")
    a.scatter(rpm[hover_idx],thrust[hover_idx],s=50,color=INK,zorder=5)
    a.annotate(f"悬停 {rpm[hover_idx]:.0f} RPM / {thrust[hover_idx]:.3f} N",(rpm[hover_idx],thrust[hover_idx]),xytext=(6600,5.0),arrowprops={"arrowstyle":"->","color":INK},fontsize=11)
    a.set_ylabel("单涵道推力 / N");a.set_title("先看推力，再检查该转速能否由电机达到")
    a.legend(loc="upper left",ncol=2,fontsize=9);a.set_ylim(0,max(thrust[valid])*1.12)
    for key,color,label in [("MotorEquivalent_A",BLUE,"电机等效电流"),("Bus_A",TEAL,"母线电流")]:
        b.plot(rpm,np.where(valid,column(rows,key),np.nan),color=color,lw=2,label=label)
        b.scatter(rpm[hover_idx],float(rows[hover_idx][key]),color=color,s=25)
    b.axhline(10,color=ORANGE,ls="--",label="持续阈值 10 A")
    b.axhline(20,color=RED,ls=":",label="短时阈值 20 A")
    b.set_ylabel("电流 / A");b.set_ylim(0,23);b.set_title("电机电流与母线电流分别筛选");b.legend(fontsize=9)
    c.plot(rpm,np.where(valid,column(rows,"Duty")*100,np.nan),color=BLUE,lw=2,label="所需电压 / 11.1 V")
    c.axhline(100,color=RED,ls="--",label="电压需求上限 100%")
    duty=float(rows[hover_idx]["Duty"])*100
    c.scatter(rpm[hover_idx],duty,color=TEAL,s=35,zorder=4)
    c.annotate(f"悬停 {duty:.2f}%",(rpm[hover_idx],duty),xytext=(6500,40),arrowprops={"arrowstyle":"->","color":TEAL},color=TEAL)
    c.set_ylabel("电压需求比 / %");c.set_ylim(0,150);c.set_title("电压需求比不是实测油门");c.legend(fontsize=9)
    for ax in [a,b,c]:ax.set_xlim(2000,13000);ax.set_xlabel("转速 / RPM");ax.grid();ax.set_axisbelow(True)
    finish(fig,"04_operating_envelope.png","29.14 W 的悬停点，气动与电气都必须有效","Candidate 122 · 11.1 V · 128 叶素 · kD = 1.25；每条线只连接相邻有效采样",
           [RAW/"performance_map.csv",RAW/"finalists_128.csv"],"断线表示无有效样本或未通过筛选，不是零推力；不插值跨越无效区间。\n电流阈值是模型假设，采样包络不能代替热测试或实测电机标定。",
           metrics={"hover_row":{key:float(rows[hover_idx][key]) for key in ["RPM","TotalThrust_N","Electrical_W","MotorEquivalent_A","Bus_A","Duty"]}})


def iterations() -> None:
    path=ROOT/"simulation_results/iteration_comparison.csv";rows=read_csv(path)
    fig,ax=plt.subplots(figsize=(13.6,5.6));fig.subplots_adjust(left=0.075,right=0.97,top=0.77,bottom=0.23)
    y=column(rows,"HoverPower_W_perMotor");bars=ax.bar(np.arange(5),y,color=[GRAY,BLUE,BLUE,BLUE,TEAL],width=0.62)
    bars[0].set_hatch("///");bars[0].set_edgecolor("white")
    for bar,value in zip(bars,y):ax.text(bar.get_x()+bar.get_width()/2,value+4,f"{value:.2f} W",ha="center",fontweight="bold")
    ax.axvline(3.5,color=ORANGE,ls="--")
    ax.text(1.5,176,"2000 g 设计工况",ha="center",color=BLUE)
    ax.text(4,100,"620 g\n重新定义任务\n并重新优化",ha="center",color=TEAL,fontsize=12)
    ax.set_xticks(range(5),["V1（人工演示）","V2","V3","V4","620 g 任务"])
    ax.set_ylabel("预测悬停电输入功率 / W / 电机");ax.set_ylim(0,195);ax.grid(axis="y");ax.set_axisbelow(True)
    reduction=(1-y[-1]/y[-2])*100
    finish(fig,"05_design_iterations.png","主要突破来自任务质量与动力匹配","V1–V4 到 620 g：功耗变化有明确的工况变化，不能作为单独的气动效率对比",
           [path],f"V4 → 620 g 的单电机预测功耗下降约 {reduction:.1f}%，主要来自整机质量与工作点变化。\nV1 使用人工演示极线；不同阶段的极线覆盖、求解及筛选方法也有差异。")


def sensitivity() -> None:
    volt=read_csv(RAW/"voltage_mass_sensitivity.csv");duct=read_csv(RAW/"duct_sensitivity.csv")
    oldpath=ROOT/"Results_V4_20261207_164501_946/voltage_mass_sensitivity.csv";old=read_csv(oldpath)
    fig,axes=plt.subplots(1,2,figsize=(13.6,5.9));fig.subplots_adjust(left=0.075,right=0.97,top=0.77,bottom=0.23,wspace=0.28)
    a,b=axes
    a.plot(column(volt,"Voltage_V"),column(volt,"CombinedMass_kg"),"o-",color=TEAL,lw=2.4,label="620 g 桨叶：综合筛选")
    a.plot(column(old,"Voltage_V"),column(old,"CombinedMass_kg"),"s--",color=GRAY,lw=1.6,label="2000 g V4 桨叶：综合筛选")
    a.axhline(MASS,color=ORANGE,ls=":",label="当前任务质量基准")
    a.set_ylim(0,1.85);a.set_xlabel("假设负载电压 / V");a.set_ylabel("综合质量筛选上限 / kg");a.set_title("128 叶素：低电压下的采样包络");a.legend(fontsize=9)
    for r in volt:
        if float(r["Voltage_V"]) in [9.9,10.5]:
            a.annotate(f"{float(r['CombinedMass_kg']):.3f} kg",(float(r["Voltage_V"]),float(r["CombinedMass_kg"])),xytext=(0,13),textcoords="offset points",ha="center",fontsize=10,color=TEAL)
    b.plot(column(duct,"DuctRatio"),column(duct,"LowHover_W"),"o-",color=BLUE,lw=2.4)
    for r in duct:
        b.annotate(f"{float(r['LowHover_W']):.2f} W",(float(r["DuctRatio"]),float(r["LowHover_W"])),xytext=(0,10),textcoords="offset points",ha="center",fontsize=10)
    b.set_xlabel("假设涵道总推力 / 转子推力比 kD");b.set_ylabel("单电机悬停功率 / W");b.set_ylim(0,38)
    b.set_xticks(column(duct,"DuctRatio"));b.set_title("64 叶素、10.5 V：涵道假设敏感性")
    for ax in axes:ax.grid();ax.set_axisbelow(True)
    finish(fig,"06_sensitivity.png","结果对电压和涵道假设有多敏感？","左图为质量采样包络；右图保持同一几何，改变近似涵道推力比",
           [RAW/"voltage_mass_sensitivity.csv",RAW/"duct_sensitivity.csv",oldpath],"综合质量上限不是安全起飞质量，也不保证所有较轻质量都有有效悬停点。\nkD = 1.0 不是实际无涵道实验；右图不能证明真实涵道一定带来收益。")


def convergence() -> None:
    rows=read_csv(RAW/"mesh_convergence.csv");n=column(rows,"Sections")
    fig,ax=plt.subplots(figsize=(13.6,5.8));fig.subplots_adjust(left=0.085,right=0.97,top=0.77,bottom=0.24)
    keys=["NomCont_N","NomShort_N","LowCont_N","LowShort_N","Hover_W"]
    labels=["额定持续推力","额定短时推力","低电压持续推力","低电压短时推力","悬停功率（辅助观察）"]
    for key,label,color,marker in zip(keys,labels,[BLUE,ORANGE,TEAL,RED,GRAY],["o","s","x","^","D"]):
        values=column(rows,key);pct=(values/values[-1]-1)*100
        ax.plot(n,pct,marker=marker,color=color,lw=1.7,label=label)
    ax.axhline(0,color=GRAY,lw=0.8);ax.set_xticks(n);ax.set_xlabel("径向叶素数量")
    ax.set_ylabel("相对 128 叶素结果的差异 / %");ax.set_ylim(-0.85,0.45);ax.grid();ax.legend(ncol=2,fontsize=10)
    max_change=max(abs(float(rows[1][key])/float(rows[2][key])-1)*100 for key in keys[:4])
    ax.text(0.98,0.08,f"64 → 128：四项推力包络最大变化 {max_change:.3f}%\n代码判据 < 3%",transform=ax.transAxes,ha="right",fontsize=11,color=TEAL,bbox={"boxstyle":"round,pad=0.5","fc":"#edf7f6","ec":"none"})
    finish(fig,"07_mesh_convergence.png","径向离散误差较小，仍须校准物理模型","同一 Candidate 122 · 32 / 64 / 128 叶素；重合曲线代表导出的数值相同",
           [RAW/"mesh_convergence.csv"],"3% 判据针对四项推力包络；功率曲线为辅助观察。各组重新采样的 RPM 点也有差异。\n这项检查只能支持径向分辨率选择，不能说明 XFOIL、涵道、电机或热模型的真实误差小于 3%。",
           metrics={"max_64_to_128_thrust_change_pct":max_change})


def polar_points(path: Path) -> np.ndarray:
    points=[]
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        cells=line.split()
        if len(cells)<5:continue
        try: values=[float(cell) for cell in cells[:5]]
        except ValueError:continue
        points.append(values)
    return np.array(points)


def polars() -> None:
    fig,axes=plt.subplots(1,2,figsize=(13.6,5.6));fig.subplots_adjust(left=0.075,right=0.97,top=0.77,bottom=0.23,wspace=0.25)
    inputs=[]
    for name,color in zip(["NACA4412","E387","SD7037"],[BLUE,ORANGE,TEAL]):
        path=ROOT/f"Airfoil_Data/{name}_Re50000.txt";inputs.append(path);points=polar_points(path)
        for ax,kind in zip(axes,["CL","CL/CD"]):
            xs=[];ys=[]
            for i,point in enumerate(points):
                if i and point[0]-points[i-1,0]>1.001:xs.append(np.nan);ys.append(np.nan)
                xs.append(point[0]);ys.append(point[1] if kind=="CL" else point[1]/point[2] if point[2]>0 else np.nan)
            ax.plot(xs,ys,".-",ms=3.5,lw=1.7,color=color,label=name)
    for ax,label in zip(axes,["升力系数 CL","升阻比 CL/CD"]):
        ax.set_xlabel("迎角 / °");ax.set_ylabel(label);ax.grid();ax.legend()
    axes[0].set_title("同一雷诺数下的升力变化");axes[1].set_title("升阻比有参考价值，不能直接决定选型")
    finish(fig,"08_airfoil_polars.png","三种翼型参与比较，而不是预先指定 SD7037","Re = 50,000 · 原始 XFOIL 数值极线 · 与报告中的示例工况一致",
           inputs,"相邻迎角间距超过 1° 的数据段断开，不对未收敛缺口补线。数值极线不是风洞实测。\n最终选型依赖整个旋翼、电机和供电系统的任务功耗与可行性，而不是最高 CL/CD。")


def main() -> None:
    configure()
    for render in [mission_summary,selection,geometry,operating_envelope,iterations,sensitivity,convergence,polars]:
        render()
    report=ROOT/"docs/source_reports/AERO2004_Propeller_Design_Report_CN.pdf"
    SOURCES["candidate122_cad_report.png"]={"title":"报告中的 Candidate 122 概念 STEP 实体渲染", "inputs":[digest(report)],"pdf_page":8,"figure":9,"note":"Extracted embedded image, not a regenerated or dimension-verified CAD model."}
    (OUT/"figure_sources.json").write_text(json.dumps({"schema_version":1,"run":RUN,"figures":SOURCES},ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(f"Rendered 8 CSV figures to {OUT.relative_to(ROOT)}; wrote source hashes and derived metrics.")


if __name__ == "__main__":
    main()
