# V7.1 — Low-Re single-airfoil optimization

Based on V7-Smooth-Single-Airfoil. V7 remains unchanged. No spanwise airfoil blending; SD7037 is the default for all three blade counts.

## Reproduce the two comparison runs locally

```matlab
cd('D:\大三课件\2004\ProjectWeek-V5')
% A: archived polars, new geometry/search; separate timestamped output
Run_Design_V71('quick',pwd,0.857,227)
% B: regenerated consistent Ncrit=9 dataset, including low Reynolds values
exe='D:\大三课件\2004\XFOIL6.99\xfoil.exe';
folder=Prepare_V71_Airfoils(exe,9);
Run_Design_V71('quick',pwd,0.857,227,folder)
% Only after reviewing quick:
Run_Design_V71('full',pwd,0.857,227,folder)
```

The preparation wrapper calls the inherited XFOIL script, stores its data in a new V6_Polars_Ncrit9_<timestamp> folder and reports usable Re files. No overwriting the historical database. Requested Re grid: 10k, 12.5k, 15k, 17.5k, 20k, 25k, 30k, 40k, 50k, 75k, 100k, 150k, 200k, 300k. A requested grid is not a guarantee of converged results. Inspect coverage.csv and logs; missing alpha points or Re intervals remain invalid. XFOIL at very low Re is an uncertain model; experimental verification is needed. The new polar library also changes grid and possibly transition settings relative to archived data, so A/B differences cannot be attributed only to the lower Re boundary.

## Changes from V7

- Smooth single-peak chord and monotonic twist retained. Fixed quarter-chord stacking.
- Root chord no longer automatically shrinks with blade count: initial root range is 20 mm to min(35 mm, 0.89*2*pi*rootRadius/B), about 28 mm for four blades at 20 mm root radius. Existing solidity limit 0.90, angle, chord, slope checks remain. The historical V7 geometries (rounded) and additional four-blade root-biased templates are included in the seed budget.
- Same trial counts per blade count, independent search. Quick: 24 seeds + 12 offspring attempts per foil, up to 8 finalists/foil at 64 and 4 at 128. Full: 72 seeds + 4*24 offspring attempts, up to 16 at 64 and 8 at 128. Actual accepted counts may differ. Default SD7037 only; optional sixth input cell array selects other archived uniform airfoils.
- Ranking of non-passing candidates considers the nearest valid low-voltage continuous thrust to the target rather than relying only on tied NaN scores.
- At 64/128 sections, additional RPM probes near each sampled thrust crossing are explicitly recomputed. Invalid values guide probe locations only; no invalid operating point is accepted. Hover acceptance remains 100–100.3% of target, no relaxation of Re, polar or current limits.
- Diagnostics: near_hover_diagnostics.csv lists five nearest diagnostic points, even if invalid; near_hover_sections_01..05.csv lists corresponding radial Re, ReBelowMin/ReAboveMax, PolarValid, SolverValid and ForceValid. The closest diagnostic thrust is not necessarily physically valid. performance_map.csv now also includes low-voltage continuous and short screens.
- Existing BEMT, motor model, fixed duct factor, 120 s mission and mass/diameter inputs retained; same assumptions, not experimentally validated.

## Output and limitations

Results_V71_<timestamp>/comparison.csv, blade_count_controls.csv and B4_single/B2_single/B3_single folders. Use RobustPass + MeshOK + SampledEnvelopePass for numerical screening, not a physical certification. Check hover_sections.csv if valid, near_hover_sections_* if not. CAD still requires hub, connection strength, balance, clearance and structural validation.

Implementation is source-checked, not executed in MATLAB or XFOIL by the authoring assistant. No simulation results have been committed.

## Recorded full-run results (2026-12-11)

See [V7.1 full-run archive](Results_Archive/V71_Full_20261211/README.md) for selected comparison data, Candidate 143 source geometry and performance map, and outstanding verification work. The two-blade SD7037 candidate is the current minimum-power numerical result (44.110 W/motor). The previous hub STL is not a validated manufacturing design and is not included.
