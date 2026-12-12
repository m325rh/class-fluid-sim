function T = makeShapeTests(opts)
%MAKESHAPETESTS  build the circle and airfoil batch (all in air): shape_tests.csv and SHAPES_EXPECTED.md
%   T = makeShapeTests()
%   T = makeShapeTests(Hours=15)     fit every run into 15 h of simulating
%
%   Circles (diameter D = 1 cm) in a slip-walled channel 8D tall and 20D long,
%   centre 6D from the inlet and one cell above the middle (so the wake can
%   break symmetry). One test per regime of the vortex-shedding figure
%   (Wikipedia, "Vortex shedding"): unseparated flow, a fixed pair of vortices,
%   a laminar vortex street, the transition range, and the "turbulent" street.
%   Airfoils (chord c = 1 cm, Re 1000 on the chord) in a channel 5c tall and
%   10c long, quarter chord 3c from the inlet, at several angles of attack.
%
%   For each test:
%     speed       U  = Re*nu/L         (L = D for circles, c for airfoils)
%     time step   dt = min(CFL*dx/U, 0.24*dx^2/nu)
%                   CFL 0.9 in the free stream (the old batch used 0.5): the
%                   semi-Lagrangian step blurs least near 1 cell per step, and
%                   the flow next to the body (up to ~1.5U, ~1.4 cells/step) is
%                   still stable (checked on the Mac before this batch)
%     Re_eff      Re/(1 + Re*k/N), k = max((1-CFL)/2, 0.1), N = cells across L:
%                   the numerical viscosity of the advection, ~k*U*dx. k = 0.1 at
%                   high CFL because the wake moves slower than U (rough)
%     run length  in L/U, see the list; the averages use the end of the run

    arguments
        opts.Hours (1,1) double = 15            %longest a run may simulate for (maintenance)
        opts.Frames (1,1) double = 600          %video frames per run
        opts.Folder string = ""
    end
    here = fileparts(mfilename('fullpath'));
    folder = opts.Folder;  if folder == "", folder = here; end
    rho = 1.225;  nu = 1.5e-5;                  %air at 20 C
    L = 0.01;                                   %circle diameter / airfoil chord [m]

    %name, shape, AoA, Re, cells across L, CFL, run [total spin-up settle controller] in L/U,
    %   the figure's regime, what the wake should do (for the checks)
    list = {
      "C01_circle_Re2",       "circle",    0, 2,    16, 0.9, [40 20 8 6],   "unseparated flow (Re < 5)",                         "steady wake"
      "C02_circle_Re30",      "circle",    0, 30,   30, 0.9, [60 30 10 8],  "fixed pair of vortices (5 < Re < 40)",              "steady wake"
      "C03_circle_Re100",     "circle",    0, 100,  40, 0.9, [150 50 15 12],"laminar vortex street (40 < Re < 150)",             "vortex shedding"
      "C04_circle_Re200",     "circle",    0, 200,  40, 0.9, [150 50 15 12],"laminar street / transition (150 < Re < 300)",      "vortex shedding"
      "C05_circle_Re1000",    "circle",    0, 1000, 48, 0.9, [150 50 15 12],"'turbulent' street (Re > 300; 2D, see notes)",      "vortex shedding"
      "C06_circle_Re5000",    "circle",    0, 5000, 48, 0.9, [150 50 15 12],"'turbulent' street (Re > 300; 2D, see notes)",      "vortex shedding"
      "F01_naca0012_a0",      "naca0012",  0, 1000, 80, 0.9, [45 15 10 8],  "symmetric airfoil, no lift",                        "steady wake"
      "F02_naca0012_a4",      "naca0012",  4, 1000, 80, 0.9, [45 15 10 8],  "attached flow, lift grows with angle",              "steady wake"
      "F03_naca0012_a8",      "naca0012",  8, 1000, 80, 0.9, [45 15 10 8],  "separation starts near the trailing edge",          "borderline (may or may not shed)"
      "F04_naca0012_a12",     "naca0012", 12, 1000, 80, 0.9, [45 15 10 8],  "separated, unsteady (low-Re stall is gradual)",     "vortex shedding"
      "F05_naca0012_a20",     "naca0012", 20, 1000, 80, 0.9, [45 15 10 8],  "stalled: bluff-body vortex street",                 "vortex shedding"
      "F06_naca4412_a0",      "naca4412",  0, 1000, 80, 0.9, [45 15 10 8],  "cambered: lift at zero angle",                      "steady wake"
      "F07_naca4412_a4",      "naca4412",  4, 1000, 80, 0.9, [45 15 10 8],  "cambered, attached",                                "borderline (may or may not shed)"
      "F08_naca4412_a8",      "naca4412",  8, 1000, 80, 0.9, [45 15 10 8],  "cambered, separating",                              "vortex shedding"
      "F09_naca4412_a12",     "naca4412", 12, 1000, 80, 0.9, [45 15 10 8],  "cambered, separated",                               "vortex shedding"
    };

    n = size(list, 1);
    T = table();
    for k = 1:n
        [name, shape, aoa, Re, N, cflT, Ts, figRegime, regime] = list{k, :};
        w = L/N;
        U = Re*nu/L;
        dt = min(cflT*w/U, 0.24*w^2/nu);
        cfl = U*dt/w;
        kNum = max((1 - cfl)/2, 0.1);
        ReEff = Re/(1 + Re*kNum/N);
        tU = L/U;
        nSteps = ceil(Ts(1)*tU/dt);
        if shape == "circle"
            xt = 20*N;  yt = 8*N;  H = 8*L;
            x0 = 6*L;  y0 = yt*w/2 + w;
            [cdLo, cdHi, stLo, stHi, clLo, clHi] = circleGuess(ReEff);
            cdMid = sqrt(cdLo*cdHi);
        else
            xt = 10*N;  yt = 5*N;  H = 5*L;
            x0 = 3*L;  y0 = yt*w/2;
            [cdLo, cdHi, stLo, stHi, clLo, clHi] = airfoilGuess(shape, aoa, ReEff);
            cdMid = sqrt(cdLo*cdHi);
        end
        mask = shapeMask(shape, xt, yt, w, x0, y0, Size=L, AoA=aoa);
        [~, jj] = find(mask);
        height_ = (max(jj) - min(jj) + 1)*w;    %frontal height (blockage)
        dP = rho*U^2*(1 + 20/Re) + 0.5*rho*U^2*cdMid*L/H;
        r = table();
        r.id = k;
        r.name = name;
        r.shape = shape;
        r.AoA = aoa;
        r.fluid = "air";
        r.Re = Re;
        r.AR = NaN;                             %(collectResults reads it)
        r.U = U;
        r.RefLength = L;
        r.CellsAcross = N;
        r.Width = w;
        r.Xtiles = xt;
        r.Ytiles = yt;
        r.X0 = x0;
        r.Y0 = y0;
        r.blockage = height_/H;
        r.PIn = 2*dP;
        r.POut = dP;
        r.Dt = dt;
        r.NSteps = nSteps;
        r.SaveEvery = max(1, round(nSteps/opts.Frames));
        r.MaxIters = 20000;
        r.Tol = 1e-4*0.5*rho*U^2;
        r.U0 = U;
        r.TargetSpeed = U;
        r.ControlUntil = Ts(2)*tU;
        r.ControlTime = Ts(4)*tU;
        r.AvgFrom = (Ts(2) + Ts(3))*tU;
        r.simSeconds = nSteps*dt;
        r.flowThroughs = Ts(1);
        r.CFL = cfl;
        r.viscNumber = nu*dt/w^2;
        r.ReEff = ReEff;
        r.cells = xt*yt;
        r.estHours = nSteps*secondsPerStep(xt*yt)/3600;
        r.figRegime = figRegime;
        r.regime = regime;
        r.CdLo = cdLo;  r.CdHi = cdHi;
        r.ClLo = clLo;  r.ClHi = clHi;
        r.StLo = stLo;  r.StHi = stHi;
        r.pair = "";
        T = [T; r]; %#ok<AGROW>
    end
    if any(T.estHours > opts.Hours)
        warning('makeShapeTests:long', 'tests %s are estimated over %g h', ...
                strjoin(T.name(T.estHours > opts.Hours), ', '), opts.Hours);
    end
    writetable(T, fullfile(folder, 'shape_tests.csv'));
    writeExpected(T, fullfile(folder, 'SHAPES_EXPECTED.md'));
    fprintf('wrote %d tests to %s\n', n, fullfile(folder, 'shape_tests.csv'));
    fprintf('longest run ~%.1f h, total ~%.0f core-hours\n', max(T.estHours), 2*sum(T.estHours));
end

function s = secondsPerStep(cells)
    %cluster time per step: Mac timings (3.0 s/step at 960x384, 2 threads, 4 runs at once)
    %x 1.33; grows faster than the cell count (more pressure iterations on bigger grids)
    s = 1.4*(cells/172800)^1.4;
end

function [cdLo, cdHi, stLo, stHi, clLo, clHi] = circleGuess(Re)
    %2D circular cylinder, unbounded (Tritton 1959, Henderson 1995, Williamson 1996),
    %raised ~15% for the 1/8 blockage of the channel. 2D simulations above Re ~200
    %keep a strong regular street, so Cd stays high (~1.4-1.6) instead of dropping
    ReT = [1     2    5    10   20   40   60   100  200  500  1000 5000];
    CdT = [11.0  7.0  4.0  2.9  2.1  1.6  1.45 1.37 1.34 1.4  1.5  1.55];
    StT = [NaN   NaN  NaN  NaN  NaN  NaN  0.14 0.165 0.195 0.22 0.23 0.24];
    Rc = min(max(Re, ReT(1)), ReT(end));
    cd = 1.15*interp1(log(ReT), CdT, log(Rc));
    cdLo = 0.8*cd;  cdHi = 1.3*cd;
    clLo = -0.05;  clHi = 0.05;
    if Re < 45
        stLo = NaN;  stHi = NaN;
    else
        st = 1.08*interp1(log(ReT(7:end)), StT(7:end), log(max(Rc, 60)));
        stLo = st - 0.03;  stHi = st + 0.03;
    end
end

function [cdLo, cdHi, stLo, stHi, clLo, clHi] = airfoilGuess(shape, aoa, Re)
    %low-Re airfoils (Kunz & Kroo 2001; Kurtulus 2015, NACA 0012 at Re 1000):
    %Cd0 ~ laminar friction on both sides x form factor, lift slope well below 2*pi
    %(thick viscous layers), gradual stall with shedding from ~8-10 degrees
    a = deg2rad(aoa);
    cd0 = 2*1.328/sqrt(Re)*1.25;                %laminar skin friction x thickness factor
    camber = 0;
    if shape == "naca4412", camber = deg2rad(4); end   %zero-lift angle ~ -4 deg
    aEff = a + camber;
    slope = 2*pi*0.6;                           %low-Re lift slope, ~60% of thin-airfoil theory
    clLin = slope*min(aEff, deg2rad(10)) + 0.9*max(0, aEff - deg2rad(10));   %flattens past ~10 deg
    clLo = clLin - 0.15 - 0.15*abs(clLin);  clHi = clLin + 0.15 + 0.15*abs(clLin);
    cd = cd0 + 1.2*sin(a)^2 + 0.4*sin(aEff)^2;   %pressure drag grows as the flow separates
    cdLo = 0.75*cd;  cdHi = 1.35*cd;
    if aoa >= 8                                 %St ~0.2 on the frontal height c*(sin(a) + 0.12), so on the
        st = 0.2/(sin(a) + 0.12);               %chord it's higher (Mac test, 16 deg: 0.52)
        stLo = 0.65*st;  stHi = 1.4*st;
    else
        stLo = NaN;  stHi = NaN;
    end
end

function writeExpected(T, file)
    fid = fopen(file, 'w');
    c = onCleanup(@() fclose(fid));
    p = @(varargin) fprintf(fid, varargin{:});
    p('# Circles and airfoils: expected values\n\n');
    p('Generated by `makeShapeTests.m` (edit and rerun it to change the tests). Everything is in air ');
    p('(rho = 1.225 kg/m^3, nu = 1.5e-5 m^2/s); only Re matters, so water would give the same flows.\n\n');
    p('## Setup\n\n');
    p('- **Circles:** diameter D = 1 cm, in a channel 8D tall and 20D long with slip walls (blockage 1/8). ');
    p('Centre 6D from the inlet, one cell above the middle so the wake can break symmetry.\n');
    p('- **Airfoils:** NACA 0012 (symmetric) and NACA 4412 (4%% camber), chord c = 1 cm, in a channel 5c tall and 10c long. ');
    p('Rotated nose-up about the quarter chord, which sits 3c from the inlet. The trailing edge is thickened to 2 cells, ');
    p('because the solver needs every part of a solid to be at least 2 cells thick along rows and columns.\n');
    p('- Same driving as the rectangles: start at uniform U, a controller tunes the inlet pressure until the inflow is U, then freezes it. ');
    p('Cd = drag/(0.5 rho U^2 L), Cl = lift/(0.5 rho U^2 L), St = f L/U, with L = D or c. Lift is +y (up).\n');
    p('- New outputs for this batch: `vorticity.avi` (red = counter-clockwise spin, blue = clockwise) and ');
    p('`streamlines.png` / `streamlines_zoom.png` (last frame). They show the regimes far better than the quiver videos.\n\n');
    p('## The regimes (Wikipedia, "Vortex shedding")\n\n');
    p('| Re | flow | what to look for |\n|---|---|---|\n');
    p('| < 5 | unseparated | streamlines hug the whole circle; vorticity attached, symmetric front-to-back almost |\n');
    p('| 5-40 | fixed pair of vortices | closed recirculation bubble behind it in `streamlines_zoom.png`, two still blobs of opposite colour in the vorticity video; the bubble grows with Re (about 1D long at Re 20, 2D at Re 40) |\n');
    p('| 40-150 | laminar vortex street | alternating red/blue vortices, very regular; lift oscillates; St ~0.16-0.19 |\n');
    p('| 150-300 | transition | in real 3D flow the street goes 3D here. A 2D simulation can''t do that, so it stays a regular street |\n');
    p('| > 300 | turbulent street | in 2D: stronger, tighter vortices, irregular in their details, smaller structures in the wake |\n\n');
    p('**Limits of this simulation.** (1) It is 2D, and real turbulence is 3D (vortex stretching), so no run here can be truly turbulent. ');
    p('High-Re 2D runs show what 2D flow does at high Re: a strong, partly irregular street. ');
    p('(2) The advection step adds numerical viscosity, so the flow behaves like a lower Re, the `Re_eff` column (rough). ');
    p('It levels off at about N/0.1 = 10x the cells across the body however high the nominal Re goes, which is why C06 at Re 5000 ');
    p('only gets Re_eff ~%.0f. Read the high-Re circles as "as turbulent as this grid allows". A finer grid raises the ceiling, at about 8x the cost for 2x the cells.\n\n', T.ReEff(T.name == "C06_circle_Re5000"));
    p('**Low-Re airfoils** behave very differently from textbook (Re ~ 10^6) airfoils: thick viscous layers, Cd ~0.1-0.2 at zero angle ');
    p('instead of ~0.01, a lift slope well below 2 pi per radian, and a gradual stall with vortex shedding from ~8-10 degrees. ');
    p('Expected ranges are rough (Kunz & Kroo 2001; Kurtulus 2015), evaluated at Re_eff.\n\n');
    p('**Shear sign.** As in the rectangle batch, get_F_cell''s shear term looks like the force on the *fluid*. ');
    p('Each run prints Cd, the pressure-only Cd, and Cd with the shear sign flipped (`CdShearFlipped` in results.csv). ');
    p('Friction is a large part of airfoil drag at this Re, so check this one.\n\n');
    p('## Run settings\n\n');
    p('| id | test | Re | AoA | cells across L | grid | blockage | U [m/s] | dt [s] | steps | L/U run | CFL | est. hours |\n');
    p('|---|---|---|---|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(T)
        r = T(k, :);
        p('| %d | %s | %g | %g | %d | %d x %d | %.2f | %.4g | %.3g | %d | %d | %.2f | %.1f |\n', r.id, r.name, r.Re, ...
          r.AoA, r.CellsAcross, r.Xtiles, r.Ytiles, r.blockage, r.U, r.Dt, r.NSteps, r.flowThroughs, r.CFL, r.estHours);
    end
    p('\nHours are estimates for the cluster (2 cores) from Mac timings; runs that take longer stop before the time limit and still save their results and videos.\n\n');
    p('## Expected values\n\n');
    p('| id | test | Re | Re_eff | regime (figure) | wake | Cd | Cl | St |\n|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(T)
        r = T(k, :);
        if isnan(r.StLo), st = "none (steady)"; else, st = sprintf('%.2f-%.2f', r.StLo, r.StHi); end
        p('| %d | %s | %g | %.0f | %s | %s | %.2g-%.2g | %.2f to %.2f | %s |\n', r.id, r.name, r.Re, r.ReEff, ...
          r.figRegime, r.regime, r.CdLo, r.CdHi, r.ClLo, r.ClHi, st);
    end
    p('\nCircle St is for the channel (blockage raises it ~8%%). Airfoil St is on the chord.\n');
end
