# V7.1 low-Re full run — 2026-12-11

## Numerical design snapshot (not flight certification)
Source run: Results_V71_20261211_144106_923, SD7037 only, Ncrit=9, Re target grid 10k–300k, 857 g moving mass, 227 mm nominal diameter, two ducts, 120 s hover, 10.5 V loaded supply, 11.1 V nominal, kD=1.25 (unvalidated), 10 A continuous and 20 A short numerical screening limits. Target per duct 4.2021 N, short-time target 5.2527 N. All three selected candidates passed numerical, mesh and sampled envelope screens.

| Blades | Candidate | Hover input W/motor | Hover RPM | Low-V continuous thrust N | Low-V short thrust N | 120 s total mAh |
|---|---|---|---|---|---|---|
| 2 | 143 | 44.110 | 5732 | 7.028 | 9.765 | 295.94 |
| 3 | 154 | 45.424 | 4954 | 5.955 | 11.669 | 304.28 |
| 4 | 152 | 47.494 | 4680 | 5.485 | 11.625 | 317.42 |

Candidate 143 is the lowest-power *sampled* passing candidate. B4 uses 7.67% more electrical power than B2 (B2 uses 7.13% less than B4). The B2 optimum is not a global optimum; the next candidate 138 differs by only 0.00073 W, below practical model precision. The 64/128 hover power difference for 143 is about 0.031%. No claim that two blades are universally superior.

## Provenance and contents
- comparison.csv: selected fields from the user's full-run MATLAB console summary; B2 precision from the original finalists_128.csv. Three/four blade detailed CSVs were not supplied.
- Candidate143_B2/: original numerical CSV values from Candidate143_B2_single.zip (line endings normalized), including the complete 375-point performance map, 128-element hover data, design geometry, mesh convergence, refined candidates and polar coverage.
- normalized_section.csv: recovered from the original section_001.csv by inverse quarter-chord rotation and chord normalization; 201 ordered TE–LE–TE points. Chordwise coordinates follow the original cosine grid, ordinates retained to 12 significant digits. Before rounding, reconstruction of all 81 original sections from the normalized section and blade_geometry.csv matched the ZIP to about 1.4e-13 mm. The provided MATLAB reconstruction helper has not been executed in MATLAB.
- Raw XFOIL polar files, complete B3/B4 runs, search_state.mat and duplicate image outputs are not archived here. Keep the original local ZIP and polar directory to reproduce the optimization.

## Geometry status — do not manufacture as final
B2 root chord 34.796 mm, maximum chord 38.229 mm, tip chord 13.890 mm, root twist 40.152 deg, tip twist 10.301 deg, root radius 20 mm, tip radius 113.5 mm. The aerodynamic geometry is archived without hub. A previous concept STL used a 26 mm OD, 5.5 mm thick hub and nominal 6.2 mm clearance bore for the M6 adapter shown in the supplied SunnySky motor drawing (bare shaft 3 mm; M6 threaded segment 11.5 mm). These hub dimensions were design choices, not OEM dimensions. Its root-to-hub transition showed an objectionable contour in CAD inspection; it is intentionally NOT committed as a manufacturing model. Further root geometry/transition and structural work is required.

## Next validation
1. Repair/assess root-to-hub geometry, quantify surface smoothness and clearance. If changing aerodynamic span geometry, rerun BEMT.
2. CFD on the actual rotor + duct + supports: start around 4000, 5000, 5732, 6000, 6500, 7500 RPM, check thrust and torque convergence, mesh independence, transition-model sensitivity and tip clearance. Compute rotor and duct thrust separately; no imposed kD gain in CFD.
3. Match CFD torque to motor voltage/current capability at 10.5 V; verify target and peak thrust and 120 s energy/thermal limits.
4. FEA with printed-material properties, centrifugal and aerodynamic loads, root/hub stresses, deformation, modal/fatigue and fastener checks.
5. Flight dynamics / control allocation: actual actuator configuration, control authority and 120 s stable hover. Two fixed-speed-controlled rotors alone do not generally give independent full attitude control.
6. Guarded thrust-stand tests, balance, mounting fit and clearance before flight. No CFD, FEA, closed-loop flight or physical validation has yet been completed.

For the archived geometry only, run MATLAB in Candidate143_B2 and call rebuild_sections. For a new optimization see README_V71.md at repository root.
