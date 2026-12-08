# V5 — Expanded airfoil optimisation

This branch keeps all previous MATLAB scripts and historical results unchanged. V5 uses a separate `V5_data/` workspace. It is a numerical study, not a certified flight or manufacturing design.

## Airfoil catalog and source

15 candidates from the UIUC Airfoil Coordinates Database:
https://m-selig.web.engr.illinois.edu/ads/coord_database.html

- Baselines: NACA2412, NACA4412, NACA2408
- Eppler: E387, E193, E205
- Selig/Donovan: SD7003, SD7032, SD7037, SD7062
- Drela: AG24, AG35, AG36
- High lift: S1223, FX63-137 (file name FX63137)

NACA2408 replaces the originally proposed NACA4408 because the former has a verified coordinate entry. UIUC coordinates are geometry inputs, not wind-tunnel validation of our propeller. Fresh polars for all 15 candidates use the same XFOIL settings. HTTP 403 fix: V5_UIUC_coordinates.json bundles all 15 coordinate files from the AeroSandbox UIUC mirror (https://github.com/peterdsharpe/AeroSandbox/tree/master/aerosandbox/geometry/airfoil/airfoil_database), with per-file Git blob SHA and UIUC upstream reference. Preparation uses this snapshot offline, preserves source text and normalizes coordinate format. Mirror coordinates are not claimed byte-identical to the latest official UIUC files. No websave is required. Existing polar files are invalidated if the coordinate snapshot changes.

Reynolds grid: 20k, 30k, 50k, 75k, 100k, 125k, 150k, 200k, 300k.
AoA: -8 to +15 degrees, 0.5-degree planned step; separate positive/negative sweeps, 300 iterations. 135 polar datasets, 6345 distinct planned AoA points; actual convergence may be lower. Nonconverged points are not fabricated. All 135 files must have at least eight distinct valid rows for the design run; gaps greater than 1 degree or out-of-range final operating points remain invalid. Inspect XFOIL logs and polar_preparation.csv; no claim of physical validation.

## Windows PowerShell

Fresh checkout (run from a parent folder):

```powershell
git clone --branch feature/expanded-airfoil-optimisation --single-branch https://github.com/ssybh2/ProjectWeek.git ProjectWeek-V5
cd ProjectWeek-V5
```

If you already have the repository, keep the current checkout intact:

```powershell
git fetch origin
git worktree add --track -b feature/expanded-airfoil-optimisation ../ProjectWeek-V5 origin/feature/expanded-airfoil-optimisation
cd ../ProjectWeek-V5
```

Requires MATLAB and working XFOIL 6.99 installed separately, and MATLAB on PATH for the following commands. Replace the executable path with your actual XFOIL path:

```powershell
$env:XFOIL_EXE = 'C:\path\to\xfoil.exe'
Test-Path $env:XFOIL_EXE
matlab -batch "Prepare_V5_Airfoils(getenv('XFOIL_EXE'))"
matlab -batch "Run_Design_V5('quick',[],0.857,227)"
```

Alternatively, from MATLAB with the repository as Current Folder:
```matlab
Prepare_V5_Airfoils('C:\path\to\xfoil.exe')
Run_Design_V5('quick',[],0.857,227)
```

Preparation uses the bundled offline coordinate snapshot and resumes existing valid polar files. To regenerate, call Prepare_V5_Airfoils(exe,[],true); it overwrites only V5 workspace inputs. If a condition fails, inspect the logs and rerun; do not silently omit that airfoil.

Full equal-budget comparison, once quick mode works:
```powershell
matlab -batch "Run_Design_V5('full',[],0.620,230)"
matlab -batch "Run_Design_V5('full',[],0.857,227)"
```

First case is historical mission comparison (not compliant geometry); second is proposed updated design using estimated 857 g equivalent moving mass and 227 mm nominal diameter. Actual swept diameter must be checked against strict <230 mm rule; actual moving mass must be measured. Existing assumptions: two KV980 motors, 3S battery, 11.1/10.5 V screening, 10 A provisional continuous and 20 A short thresholds, assumed duct ratio 1.25, TWR 1.25, 120 s, 2200 mAh with 80% usable and 5 W auxiliary power.

## Search strategy

- Common deterministic geometry templates and seeded random proposals per airfoil; B=2/3/4. Local search allocates the same proposal budget per airfoil, with accepted counts varying after geometry bounds. Quick mode attempts up to 72 per foil, full up to 187 per foil.
- 32 radial elements for coarse search. Up to 4 (quick) / 12 (full) leading candidates per airfoil enter 64-element review; up to 3 per airfoil enter 128-element review.
- Verify each 128-element finalist against 64-element envelopes and hover power (<3% change); rank verified robust passes ahead of non-passes. Minimise low-voltage input power subject to valid hover, mass/TWR, current, voltage and capacity screening. A finite search is not a global optimum proof.

## Outputs

Each run writes a timestamped Results_V5_* folder and ZIP inside V5_data:
- candidate_rankings.csv, pareto_front.csv, search_state.mat
- airfoil_screening.csv: attempted/accepted counts and coarse/refined passes by foil
- finalists_64.csv, finalists_128.csv, airfoil_best_128.csv
- hover_local_operating_points.csv: radial Re, actual model AoA, relative/tangential velocity, CL/CD inputs at selected low-voltage hover point (only if valid near-target hover exists)
- blade_geometry.csv, control_points.csv, CAD_Sections, performance_map.csv
- voltage_mass_sensitivity.csv, duct_sensitivity.csv, mesh_convergence.csv, polar_coverage.csv
- airfoil_power_comparison.png, geometry/performance figures, summary.txt

No new MATLAB/XFOIL results are asserted at branch creation. The code requires a native MATLAB/XFOIL run to establish numerical results. Structural, thermal, battery-discharge, printed-surface roughness and actual duct performance remain unvalidated. Do not use generated CAD as flight-ready geometry.
