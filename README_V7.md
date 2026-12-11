# V7 — Smooth single-airfoil propeller design

V7 temporarily suspends spanwise airfoil blending. Each candidate uses one airfoil over its whole aerodynamic span. Existing XFOIL data are reused, with no new simulation results committed. V6 remains unchanged.

## Run locally

```matlab
cd('D:\大三课件\2004\ProjectWeek-V5')
Run_Design_V7('quick',pwd,0.857,227)
% Only after quick succeeds:
Run_Design_V7('full',pwd,0.857,227)
```

857 g and 227 mm are provisional comparison inputs. Replace with measured moving mass and desired nominal diameter. Existing local Design_Config.m supplies motor and duct parameters; explicit mass and diameter override its values. The legacy fixed kD and motor assumptions are unvalidated.

## Geometry

Six design variables: root chord, maximum chord, tip chord, peak position (fraction of aerodynamic span), template RPM and template incidence. The quintic smoothstep H(t)=10t^3-15t^4+6t^5 gives a single chord maximum with continuous first and second derivatives. Chord is non-decreasing before the maximum and non-increasing after it. Twist uses atan2d(vi,omega*r)+alpha_design; its derivative is negative for positive vi and omega. The actual angle of attack is computed by BEMT, not assumed equal to template incidence. No independent radial control point perturbations. Fixed quarter-chord stacking line. These are engineering restrictions for the present project, not universal optimality rules. Geometry and CAD are still aerodynamic concepts, not a validated solid, hub or fatigue-safe design.

## Study design

- Independent B=4, 2, 3 groups; all use the same airfoil database and initial random draws (chord scale changes with blade count).
- For each blade count, each airfoil gets separate seed and local search budgets and independent 64/128-element refinement slots, so no airfoil is discarded solely because another dominates a coarse global ranking.
- Existing strict polar coverage and motor/electrical checks; same 120 s task and 10.5 V low-voltage condition.
- Matched chord and equal-solidity controls use the same two-blade reference; invalid geometries are reported, not silently changed.
- Compare input power at matched thrust only when RobustPass, MeshOK and SampledEnvelopePass are true. No guarantee of a globally optimal solution. CAD and structural validation remain necessary. No assumption of a printing-induced drag reduction.

## Outputs

Results_V7_<timestamp>/comparison.csv, comparison_power.png, blade_count_controls.csv, configuration.mat.
Each B4_single, B2_single, B3_single folder includes candidate rankings, finalists_64/128, performance_map, mesh_convergence, design_parameters.csv, blade_geometry.csv, hover_sections.csv (if valid hover), airfoil_distribution.csv, edge_geometry.csv, geometry.png, planform.png, blade_3d.png and CAD_Sections (81 spanwise sections if CAD export succeeds).

V6 XFOIL preparation script can still be used with a single uniform foil per candidate; no blending is performed by V7.

Status: source prepared and checked remotely, not executed in MATLAB or XFOIL. Start with quick and inspect exported geometry before full runs.
