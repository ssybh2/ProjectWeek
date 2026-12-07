# ProjectWeek — Twin Ducted Propeller Design V4

MATLAB numerical research tool for the 2 kg, 230 mm, twin-duct aircraft. V4 extends the V3 study with reproducible randomized search, Pareto selection, simultaneous chord/twist mutation, motor-voltage/current envelope screening, 10.5 V low-voltage screening, and 32/64/128-annulus checks.

## Existing project (Windows)

Copy/pull the two V4 MATLAB files into the existing MATLAB project directory, beside Design_Config.m and Airfoil_Data. V4 does not replace V1–V3. The repository intentionally does not include the user's local XFOIL data, executable, config paths or results.

From MATLAB, with the project directory as Current Folder:

```matlab
Run_Design_V4('quick')
Run_Design_V4('full')
```

Quick mode is a smaller search and still checks finalist meshes; full mode uses more randomized candidates and generations. The default is full. No extra MATLAB toolbox is intended; MATLAB R2019b or later recommended. Native MATLAB execution has not been verified in the authoring environment. Use quick mode first.

Optional low-Re extension (uses existing XFOIL 6.99 path from Design_Config.m; does not rerun the six existing Reynolds numbers):

```matlab
Extend_XFOIL_V4
Run_Design_V4('full')
```

Low-Re XFOIL convergence is not guaranteed. Missing/invalid/out-of-range polar data are not considered valid final samples. V4 accepts merged XFOIL polar text files named NACA4412_Re100000.txt etc. in Airfoil_Data and automatically discovers Re=20000 files if present. The optional second argument points to a different existing project directory, e.g. Run_Design_V4('quick','D:/my/project').

## Inputs and limits

Default: two 230 mm propellers, 2 kg, 980 RPM/V, 11.1 V, equivalent 0.123 ohm motor resistance, 0.7 A no-load current, assumed 1.25 duct thrust ratio, 10 A provisional continuous screening threshold, 20 A short screening threshold, 1.25 peak TWR. Existing Design_Config.m overrides matching defaults. No automatic raising of limits. Neither threshold nor simplified duct/motor model is thermally or experimentally validated. The loaded voltage cases are sensitivity assumptions, not a battery discharge model.

The geometry has six chord-offset and six twist-offset controls, with PCHIP interpolation and bounds on chord, twist, local solidity and gradients. The V3 winning template is included with zero offsets. V4 uses sampled BEMT inflow roots, the V3 approximate duct momentum relation and open-rotor Prandtl losses. The motor model uses required voltage = RPM/KV + R*I, electrical power = V_motor*I/eta_ESC, bus current = power/V_bus. Final samples must satisfy polar coverage, residual, positive forces, voltage and both current checks. No extrapolated polar sample is accepted.

The Pareto objectives are nominal combined mass, low-voltage combined mass, low-voltage short thrust and nominal hover power. The reported hover power is the lowest sampled power at or above target thrust within the short electrical screen; it is not an exact-target or certified continuous hover measurement. Combined mass is min(continuous lift mass, short lift mass / target TWR). Ranking uses an explicit weighted score; the Pareto set is exported separately. Search is finite/stochastic, not a proven global optimum. Candidate maxima are sampled, not certified upper bounds. A zero envelope means no valid positive sample; NaN hover power means the target was not found in valid short-screen samples. 64/128 comparison checks four envelope metrics within 3%; it is not proof of full convergence. A pass is only a numerical screen.

## Output

Each run writes Results_V4_<timestamp> and a matching ZIP, without overwriting V2/V3.

- summary.txt: selected finalist and numerical pass status
- candidate_rankings.csv, pareto_front.csv, search_state.mat: coarse search
- finalists_64.csv, finalists_128.csv, mesh_convergence.csv: refined ranking and resolution check
- performance_map.csv: voltage/current feasibility and invalid-sample counts
- voltage_mass_sensitivity.csv, duct_sensitivity.csv: performance sensitivity
- control_points.csv, blade_geometry.csv, CAD_Sections/: aerodynamic geometry study only
- polar_coverage.csv: input polar bounds and gaps
- pareto.png, geometry.png, performance.png, voltage_mass.png, blade_3d.png: figures if graphics export succeeds

The ZIP includes the new results only; retain source and input polars locally. Do not use any exported geometry for manufacturing or flight without structural/thermal checks and guarded thrust stand validation. Next experimental priority: RPM, torque, thrust, loaded voltage, current and motor temperature with the original commercial propeller, followed by ducted tests.

## Safe Git synchronization

For an existing non-Git MATLAB project, open PowerShell in its inner project directory, back up the directory first, then:

```powershell
git init -b main
git remote add origin https://github.com/ssybh2/ProjectWeek.git
git fetch origin main
git merge --ff-only origin/main
git branch --set-upstream-to=origin/main main
git status
```

If the folder already belongs to a Git repository, inspect git status, git remote -v and git rev-parse --show-toplevel first; do not replace an unrelated origin. For a linked clean main branch, subsequent updates: git pull --ff-only origin main. Stop on conflicts. No reset --hard or clean -fd. Existing untracked MATLAB data and old scripts are not overwritten by these commands unless a name conflicts, in which case Git should stop. Do not git add . indiscriminately; stage only intended source files.
