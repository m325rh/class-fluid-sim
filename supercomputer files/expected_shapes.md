# Circles, airfoils and rectangles: expected vs simulated drag and lift

Expected ranges are from `SHAPES_EXPECTED.md` (circles, airfoils) and `EXPECTED.md` (rectangles).
Simulated values are from the cluster runs in
`~/Downloads/fluid_videos/supercomputer_results/results_shapes/<test>/results.csv` and
`.../results/<test>/results.csv` (time-averaged over the last part of each run).

Cd = drag/(0.5 rho U^2 L), Cl = mean lift/(0.5 rho U^2 L), L = D (circles, and the rectangles' height across the flow) or c (airfoils), lift is +y.
**Cd sim** is the drag as the code computes it. **Cd sim, shear flipped** uses the shear term with
its sign reversed (the Re 2 circle suggests this is the right one: 8.96 vs Stokes/Lamb ~9.6).
✓ = inside the expected range, ↓ = below, ↑ = above.

| test | Re | Cd expected | Cd sim | Cd sim, shear flipped | Cl expected | Cl sim |
|---|---|---|---|---|---|---|
| C01 circle | 2 | 6.75 to 10.97 | 3.71 ↓ | 8.96 ✓ | -0.05 to 0.05 | -0.018 ✓ |
| C02 circle | 28 | 1.88 to 3.05 | 1.15 ↓ | 1.75 ↓ | -0.05 to 0.05 | -0.001 ✓ |
| C03 circle | 98 | 1.32 to 2.14 | 1.08 ↓ | 1.32 ✓ | -0.05 to 0.05 | -0.003 ✓ |
| C04 circle | 197 | 1.25 to 2.03 | 1.18 ↓ | 1.33 ✓ | -0.05 to 0.05 | -0.005 ✓ |
| C05 circle | 977 | 1.26 to 2.05 | 1.53 ✓ | 1.57 ✓ | -0.05 to 0.05 | -0.024 ✓ |
| C06 circle | 4808 | 1.28 to 2.08 | 1.75 ✓ | 1.76 ✓ | -0.05 to 0.05 | -0.000 ✓ |
| F01 NACA 0012, 0° | 985 | 0.12 to 0.21 | 0.011 ↓ | 0.100 ↓ | -0.15 to 0.15 | 0.000 ✓ |
| F02 NACA 0012, 4° | 985 | 0.12 to 0.22 | 0.022 ↓ | 0.107 ↓ | 0.07 to 0.45 | 0.156 ✓ |
| F03 NACA 0012, 8° | 987 | 0.14 to 0.25 | 0.053 ↓ | 0.130 ↓ | 0.30 to 0.76 | 0.255 ↓ |
| F04 NACA 0012, 12° | 986 | 0.17 to 0.31 | 0.109 ↓ | 0.182 ✓ | 0.44 to 0.94 | 0.403 ↓ |
| F05 NACA 0012, 20° | 983 | 0.26 to 0.47 | 0.308 ✓ | 0.363 ✓ | 0.54 to 1.09 | 0.715 ✓ |
| F06 NACA 4412, 0° | 985 | 0.12 to 0.22 | 0.026 ↓ | 0.107 ↓ | 0.07 to 0.45 | -0.029 ↓ |
| F07 NACA 4412, 4° | 985 | 0.13 to 0.23 | 0.022 ↓ | 0.111 ↓ | 0.30 to 0.76 | 0.162 ↓ |
| F08 NACA 4412, 8° | 986 | 0.15 to 0.27 | 0.052 ↓ | 0.140 ↓ | 0.44 to 0.94 | 0.370 ↓ |
| F09 NACA 4412, 12° | 985 | 0.18 to 0.32 | 0.117 ↓ | 0.198 ✓ | 0.49 to 1.02 | 0.577 ✓ |
| A05 rectangle AR 1 (air) | 5 | 3.4 to 5.9 | 1.93 ↓ | 5.51 ✓ | -0.05 to 0.05 | -0.003 ✓ |
| W09 rectangle AR 1 (water) | 18 | 2.3 to 4.0 | 1.51 ↓ | 2.78 ✓ | -0.05 to 0.05 | -0.002 ✓ |
| W06 rectangle AR 1 (water) | 99 | 1.4 to 2.4 | 1.58 ✓ | 1.72 ✓ | -0.05 to 0.05 | 0.001 ✓ |
| W02 rectangle AR 1 (water) | 295 | 1.3 to 2.2 | 1.92 ✓ | 1.87 ✓ | -0.05 to 0.05 | 0.017 ✓ |
| W01 rectangle AR 0.25, flat plate (water) | 285 | 1.7 to 3.0 | 2.72 ✓ | 2.73 ✓ | -0.05 to 0.05 | -0.005 ✓ |
| W04 rectangle AR 4 (water) | 298 | 1.1 to 1.9 | 1.49 ✓ | 1.36 ✓ | -0.05 to 0.05 | -0.001 ✓ |

## Notes

- **Re** is the measured one (from the actual inflow speed), slightly below the target.
- **C05 and C06 stopped early** (7158/8000 and 6384/8000 steps) at the time limit; their averages
  still cover several shedding periods.
- **Circles:** with the shear sign flipped, Cd lands in range everywhere except C02 (Re 28), which is
  ~7% below the bottom of its range. Mean lift is ~0 as it should be; the oscillating lift
  (Cl rms 0.18, 0.38, 0.84, 1.04 for C03-C06) shows the vortex street.
- **Airfoils, drag:** as computed, Cd is far below expected (friction is most of airfoil drag at this
  Re, so the shear sign matters a lot). Flipped, it is close but still mostly a bit low, likely
  because numerical viscosity makes the flow behave like Re_eff ~444, not 1000.
- **Airfoils, lift:** sign and trend with angle are right for the NACA 0012, a little low at 8-12°.
  The NACA 4412 shows almost no camber effect at 0-4°: Cl at 0° is -0.03 (expected positive) and at
  4° it equals the symmetric airfoil's. The mask itself has the camber the right way up
  (`shapeMask.m`), so this is a result of the flow, not the geometry; the 2-cell-thick trailing edge
  may be weakening the camber's effect. Lift here uses the shear term as-is (no shear-flipped
  lift is saved), so the shear sign could shift these Cl values too.
- **Rectangles** (AR = length along the flow / height D): picked to cover Re 5-300 at AR 1, plus the
  flat plate and the long block at Re 300. `EXPECTED.md` gives no lift range; the block is symmetric,
  so the -0.05 to 0.05 here is the same zero-lift check as for the circles. That older batch didn't
  save `CdShearFlipped` or `ClMean`, so they were computed from its `results.csv`:
  Cd flipped = 2 CdPressure - Cd, Cl = liftMean/(0.5 rho U^2 D). With the shear flipped, all six
  rectangles land in range; as computed, the two low-Re ones (A05, W09) are well below it, where
  friction is a large part of the drag. Shedding runs (W06, W02, W01, W04) have Cl rms 0.14, 0.56,
  0.36, 0.48.
