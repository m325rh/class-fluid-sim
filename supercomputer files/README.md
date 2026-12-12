# Supercomputer files

Run a batch of fluid simulations on Unity: 10 in water, 10 in air, each with three videos
(pressure_quiver, velocity_quiver, force_quiver) and its numbers (fluid speed, Reynolds number,
drag, Cd, lift, Strouhal number).

| file | what it does |
|---|---|
| `runFluidSim.m` | `sim_main.mlx` as a function (including the solid-face zeroing): same time step and same course files, with every setting as `Name=Value`. Saves the 3 videos and `results.mat`/`results.csv`, and prints the results. |
| `makeTests.m` | Does the rough calculations for the 20 tests (speed from Re, stable dt, pressure drop, run length) and writes `tests.csv` and `EXPECTED.md`. |
| `tests.csv` | One row per test, read by the jobs. Regenerate it with `makeTests`, don't edit it by hand. |
| `EXPECTED.md` | Expected values for every test, and how to read the results. |
| `runCase.m` | `runCase(id)` runs test `id` from `tests.csv`. Each Slurm task calls it. |
| `run_tests.sbatch` | Slurm job array: one task per test, 2 cores and 16 GB each. |
| `submit.sh` | Submits the array (makes `logs/` first). |
| `collectResults.m` | Gathers all finished tests into `results/summary.csv` and `summary.md`, checked against the expected values. |
| `download_results.sh` | Run on your Mac: copies the results and converts the videos to .mp4. |

## Using it on Unity

**0. Get these files onto Unity.** On your Mac, from the project folder:
```bash
git add "supercomputer files" visualization/FrameCanvas.m
git commit -m "Add supercomputer batch scripts"
git push
```
Then on Unity:
```bash
cd /work/pi_super_olin_edu/rhaddad/class-fluid-sim
git pull
cd "supercomputer files"
```
`FrameCanvas.m` has to be included: it fixes the >16 GB video memory error.

**1. Quick test first (about 30 min):** two short runs, to make sure MATLAB, the paths and the
videos all work on the cluster before spending hours.
```bash
./submit.sh quick
squeue -u $USER                       # wait until they're gone
tail -40 logs/fluid-tests_*_2.out     # should end with the results block and "finished"
ls results_quick/*/                   # 3 videos (.avi), results.mat, results.csv in each
```
If a log shows an error, fix that first (see "If something goes wrong").

**2. Submit all 20 tests:**
```bash
./submit.sh
```
They run side by side, 2 cores each. Most finish in about 4-8 hours. The longest (A05, air at
Re 6.7, which needs a tiny time step for the viscous term) is up to about 16 hours.
The time limit is 36 hours.

**3. Check on them:**
```bash
squeue -u $USER                                   # running / pending
tail -3 logs/fluid-tests_<jobid>_<id>.out         # progress line: step, time, inflow, drag, time left
sacct -j <jobid> --format=JobID,State,Elapsed,MaxRSS   # after: COMPLETED / FAILED / TIMEOUT
seff <jobid>_<id>                                 # CPU and memory efficiency of one task
```

**4. Collect the numbers** (on Unity, once they're done, or partway through):
```bash
matlab -batch "collectResults"
```
This prints a table of Re, speed, drag, dP*H, Cd, St, steady/shedding and checks against
`EXPECTED.md`, and saves `results/summary.csv` and `results/summary.md`.

**5. Download to your Mac** (in a Mac terminal, from this folder):
```bash
./download_results.sh
```
Everything goes to `~/Downloads/fluid_videos/supercomputer_results/results/<test>/`, with an
.mp4 next to every .avi.

## Running one simulation by hand

In MATLAB, from this folder, on Unity or the Mac:
```matlab
runCase(6)                 % test 6 from tests.csv
runCase(6, "quick")        % 2% of it
runFluidSim()              % your full_sim_script.m settings (air)
runFluidSim(Fluid="water", BlockLength=0.5, NSteps=3000, OutFolder="results/mine")
```
See `help runFluidSim` for every setting. Defaults are your `full_sim_script.m` values, except
that air uses nu = 1.5e-5 (its real value at 20 C). Pass `Nu=1e-5` to match your script exactly.
With the same settings, the function gives exactly the same fields as `sim_main.mlx` (checked:
0 difference in U, P, forces and ink after 60 steps).

## Changing the tests

Edit the `list` in `makeTests.m` (name, fluid, Re, aspect ratio), then run `makeTests` in MATLAB.
It rewrites `tests.csv` and `EXPECTED.md`. If the number of tests changes, use
`./submit.sh 1-N`. `makeTests(CellsAcross=40)` gives a finer grid, which is more accurate
but costs about 3x the compute.

## What the setup is, and why

- **Small scale (1 cm block, 0.33 mm cells):** viscosity matters at this scale, so water and air
  give different flows. At 10 cm cells the solver's own numerical smoothing swamps viscosity.
- **Each run starts from uniform flow at the target speed.** A controller then adjusts the inlet
  pressure until the inflow is exactly the target, and freezes it. The rest of the run is free,
  and the averages come only from that part. Starting from rest would take about 10x longer to
  settle, because a pressure-driven channel speeds up slowly.
- **dt** keeps the fastest flow under ~0.8 cells per step (test runs peaked at 0.9-1.0 with a 0.9 target) and nu*dt/dx^2 at 0.24 or below.
  Smaller isn't better here: each semi-Lagrangian step blurs the flow slightly, so more steps
  blur it more.
- **Pressure tolerance** is relative to the dynamic pressure (1e-4 x 0.5 rho U^2), with up to
  20000 iterations. It gave the same drag as tol = 1e-6 to 4 digits, at half the cost.
- **Videos:** 600 frames (30 s at 20 fps). At least ~9 s of each video is steady flow (the
  averaging window), and 15-17 s for the shedding cases.

## Saving and time limits

- Each test is its own Slurm task, so its videos and `results.mat` are saved the moment it finishes, whatever the other tests are doing.
- If a test is still simulating 45 min before its time limit, it stops, prints its results marked
  **stopped early** (averaged over the last part it reached) and renders the videos from what it
  simulated, so a slow run still leaves output. `collectResults` flags these runs.
- Every 30 min a run writes `checkpoint.mat` (drag, lift and inflow history so far), so even a crash
  leaves data behind.

## If something goes wrong

- **`matlab: command not found`** in a log: find the module name with `module avail matlab` and
  change `module load matlab` in `run_tests.sbatch` to it (for example `module load matlab/r2024b`).
- **Time limit rejected at submit:** check the partition's maximum with `sinfo -p cpu -o "%P %l"`
  and lower `--time` in `run_tests.sbatch`, or use a longer partition for test 15 only.
- **License errors** (many MATLABs at once): `./submit.sh 1-20%5` runs at most 5 at a time.
- **`TIMEOUT`** in sacct: rerun that test alone with a longer `--time`:
  `sbatch --array=<id> --time=2-00:00:00 run_tests.sbatch` (after `mkdir -p logs`).
- **The results say "not steady"**: that test needs a longer run. Raise its row's run length in
  `makeTests.m` (the `Ts` values).

## Circles and airfoils (second batch, air only)

15 tests in `shape_tests.csv` (expected values in `SHAPES_EXPECTED.md`):
- **C01-C06 circles** at Re 2, 30, 100, 200, 1000, 5000: one per regime of the vortex-shedding
  figure (unseparated, fixed vortex pair, laminar street, transition, "turbulent" street).
- **F01-F09 airfoils** at Re 1000 (on the chord): NACA 0012 at 0, 4, 8, 12, 20 degrees and NACA 4412
  (cambered) at 0, 4, 8, 12 degrees.

| file | what it does |
|---|---|
| `shapeMask.m` | Circle or NACA 4-digit airfoil as a solid mask. Thickens anything only 1 cell thick along a row or column (the trailing edge) to 2 cells, which `enforce_internal_U` needs. |
| `makeShapeTests.m` | Writes `shape_tests.csv` and `SHAPES_EXPECTED.md`. |
| `runShapeCase.m` | `runShapeCase(id)` runs one test (like `runCase`). Saves to `results_shapes/<test>/`. |
| `run_shapes.sbatch`, `submit_shapes.sh` | The Slurm array and its submit script. The time limit ends 15 min before the maintenance (`MAINT`, default 2026-12-13 17:00). |

Each test also saves `vorticity.avi` (red = counter-clockwise, blue = clockwise) and
`streamlines.png` / `streamlines_zoom.png`: these show the regimes best.

On Unity:
```bash
cd /work/pi_super_olin_edu/rhaddad/class-fluid-sim && git pull
cd "supercomputer files"
./submit_shapes.sh quick                 # optional 20 min check: C03 and F04 at 2%
./submit_shapes.sh                       # all 15
squeue -u $USER
tail -3 logs/fluid-shapes_<jobid>_<id>.out
matlab -batch "collectResults('results_shapes')"
```
If the maintenance moves: `MAINT="2026-12-20 08:00" ./submit_shapes.sh`.
Download on the Mac: `./download_results.sh results_shapes`.
