# 620 g / 120 s hover mission

Use the existing project and local XFOIL data. Do not change Design_Config.m; the new entry explicitly overrides mass only (defaults to 0.620 kg), keeps original diameter, motor, duct and current assumptions, and adds 120 s duration, 80% usable nominal capacity and an assumed total auxiliary load of 5 W. Nominal/10.5 V are optimization screens; 9.9 V is reported as sensitivity.

```matlab
Run_Design_620g('quick')
Run_Design_620g('full')
% Alternate mass sensitivity, if desired (kg):
Run_Design_620g('full',pwd,0.800)
```

Uses locally available Re=20000 polar files if present. No extrapolated polar sample accepted. Search includes independent chord/twist controls, lighter geometry templates and a broad-root E387 seed. Mission ranking penalizes missing near-target continuous hover and insufficient 1.25 TWR, then minimizes low-voltage per-motor hover input power. The code re-solves target thrust between adjacent valid continuous samples and accepts 0 to +0.3% thrust tolerance, with 120 s capacity screen. Pareto front separately preserves mass/peak tradeoffs. Refines finalists at 64 and 128 annuli, and compares 32/64/128. No global optimum guarantee. No native MATLAB test in authoring environment; run quick first.

Output: Results_620g_<timestamp> folder and ZIP. summary.txt and finalists_128.csv report predicted hover power, charge usage and continuous/short thrust envelopes; performance_map.csv includes reachable samples; voltage_mass_sensitivity.csv includes mass screening limits. Charge estimate includes both motors and auxiliary load at fixed loaded voltage. No battery discharge or thermal model. All exported geometry is for concept study only.

## Independent preliminary calculation

Using the archived V3 raw XFOIL polars (Re >=30000; the raw new Re=20000 polars were absent from the supplied V4 ZIP), a Python reproduction of the V4 simplified BEMT and electrical model evaluated a 243-case coarse sweep followed by a 108-case wide-root two-blade sweep. 43 of the latter had an eligible hover bracket and peak envelope on 64/128-annulus checks. The best sampled hover-power candidate in the latter sweep used E387, 2 blades, chord scale 1.5, design RPM 8500, design alpha 3.5 degrees, chord offsets [10,2,0,0,0,5] mm, zero twist offsets. At 128 annuli the exact target 3.0400615 N per duct was solved at 5739.17 RPM, 30.113 W electrical per motor, 4.509 A equivalent motor current, 6.411 V motor demand, minimum local Re 30372. At 10.5 V the battery current per motor is 2.868 A; 5 W total auxiliary power gives approximately 207 mAh over 120 s. The 1.25 TWR target of 3.800076875 N was solved at 6370.17 RPM, 40.147 W per motor, 5.381 A equivalent current, 7.162 V. These are unvalidated numerical predictions, not measured performance.

The new MATLAB program includes this seed but searches additional candidates using the local polar database. A different ranking/geometry is expected and is not evidence of real improvement without tests. The candidate's sampled combined mass limit (continuous, short/TWR, capacity) is approximately 1.275 kg at 10.5 V, 1.140 kg at 9.9 V. Not certified safe flight mass. The older V4 geometry's combined mass was 1.443 kg at 10.5 V; that design's low-thrust operating point was outside its valid polar coverage, so it cannot be used to infer exact 620 g power from its results.
