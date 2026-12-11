# Fluid simulation (ThermoSys final project)

## Purpose
This project is for learning how to simulate fluids. The person working on it writes
the physics and numerics themselves, so the code in those files should stay theirs.

## Editing rules

**Course files (the user works on these directly): make minimal changes.**
- `sim_main.mlx`, `solvePressure.m`, `solveU.m`, `getV.m`, `getA.m`, `solveInk.m`, `getINK.m`
- Don't change code, comments, names, or structure in these files without asking
  first, unless it's strictly necessary for what was requested (for example, a bug
  that stops the requested change from working). Even then, keep it as small as
  possible and say exactly what changed and why.
- Prefer explaining a problem and suggesting a fix over rewriting. Don't "tidy up",
  rename, reformat, or add comments the user didn't ask for.
- When a requested change has to touch one of these files, change only the lines it
  needs.

**Visualization, rendering, and other tooling (not course material): free reign.**
- Everything in `visualization/` (plotting, video, and their helpers). Files Claude
  creates go there, so the project root holds only the user's course files.
  `sim_main.mlx` adds it to the path at the top of its post-processing section.
- Any new helper files for plotting, video, file output, or testing.
- Videos are saved to `~/Downloads/fluid_videos` (set in `visualization/videoFolder.m`),
  not the OneDrive project folder, so they stay local to the laptop.

## Working notes
- `sim_main.mlx` is a live script (a zip file). To edit one section without touching
  the rest, edit that code block's text in `matlab/document.xml` directly and rezip,
  leaving the other files in the zip unchanged. Replace `matlab/output.xml` with an empty
  outputs document, so stale output isn't shown next to changed lines. Don't round-trip
  through export/openAndSave: the user writes `%%` comments inside code blocks, which
  that conversion would turn into section headings. Compare the paragraphs before and
  after to confirm only the intended block changed, and check the user hasn't saved
  the file in the meantime. Remind the user to close it in the MATLAB editor without
  saving, so the old copy doesn't overwrite the new one.
- `matlab.internal.liveeditor.executeAndSave(<full path to .mlx>)` runs a live script
  like the Live Editor does (useful for testing on a copy).
- MATLAB R2025a is at `/Applications/MATLAB_R2025a.app/bin/matlab` (`-batch` works).
  Test changes on copies in a scratch folder before touching project files.
- Grid convention: arrays are indexed (x, y). The first index i counts across (+x is
  right), the second index j counts up (+y is up), so `F(6,2,1)` is the cell 6 across
  and 2 up, x component.
  - `U(i,j,1)` is u on the left face of cell (i,j); `U(i,j,2)` is v on its bottom face.
  - `P(i,j)` is at the cell centre; `INK` is on cell corners, `(nx+1, ny+1, colours)`.
  - Sizes are `U: (nx+1, ny+1, 2)`, `P: (nx, ny)`, `solid: (nx, ny)`.
  - MATLAB images and `meshgrid` are (row, column) = (y, x), so the solver builds query
    points with `ndgrid` and `interp2` gets (y, x) arguments. The video helpers
    transpose a run to screen order with `visualization/screenLayout.m`.
