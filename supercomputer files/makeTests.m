function T = makeTests(opts)
%MAKETESTS  build the batch of supercomputer tests: tests.csv and EXPECTED.md
%   T = makeTests()                       writes both next to this file
%   T = makeTests(CellsAcross=40)         finer grid (about 3x the compute)
%
%   Every test is a rectangle of height D = 1 cm (across the flow) and length
%   AR*D (along it) in a slip-walled channel 8D tall and 24D long, front face
%   6D from the inlet, shifted up one cell so the wake isn't perfectly
%   symmetric (that lets vortex shedding start sooner).
%
%   For each test the rough calculations are:
%     speed      U  = Re*nu/D
%     time step  dt = min(0.8*dx/(1.6*U), 0.24*dx^2/nu)
%                     flow next to the block is up to ~1.6U, so it moves at
%                     most ~0.8 cells per step (test runs peaked at 0.9) (stable, and the semi-Lagrangian
%                     step is least diffusive near 1 cell per step), and the
%                     explicit viscous step in getA needs nu*dt/dx^2 <= 0.25
%     pressure   dP = rho*U^2*(1 + 20/Re) + 0.5*rho*U^2*Cd*D/H
%                     solveU keeps the inlet face at u = 0, so fluid appears in
%                     the fixed-pressure inlet column at rest and the pressure
%                     drop must accelerate it to U (about rho*U^2, more at low Re,
%                     fitted to two test runs), plus push against the block's drag
%                     (guessed Cd). A controller then fine-tunes the inlet pressure
%                     until the inflow is exactly U, and freezes it
%     run length in units of D/U (the time the flow takes to pass the block):
%                     Re >= 40: 150 (50 spin-up, 15 settle, 85 averaged, ~12 shedding periods)
%                     Re >= 15:  80 (40 spin-up, 10 settle, 30 averaged)
%                     below:     50 (30 spin-up,  8 settle, 12 averaged)

    arguments
        opts.CellsAcross (1,1) double = 30      %grid cells across the block height D
        opts.SecondsPerStep (1,1) double = 2    %cluster estimate at 720x240 (Mac: 1.5)
        opts.Frames (1,1) double = 600          %video frames per run (30 s at 20 fps)
        opts.Folder string = ""                 %where tests.csv / EXPECTED.md go
    end
    here = fileparts(mfilename('fullpath'));
    folder = opts.Folder;  if folder == "", folder = here; end

    D = 0.01;                                   %block height [m]
    ND = opts.CellsAcross;
    w = D/ND;
    H = 8*D;  L = 24*D;
    xt = round(L/w);  yt = round(H/w);
    fl.water = struct('rho', 997,   'nu', 1e-6);
    fl.air   = struct('rho', 1.225, 'nu', 1.5e-5);
    sameSpeed = fl.water.nu/fl.air.nu;          %air at the same speed has Re/15

    %name, fluid, Re, aspect ratio (length/height), what it pairs with
    list = {
      "W01_water_Re300_AR0.25", "water", 300,  0.25, "same speed as A01 (air, Re 20)"
      "W02_water_Re300_AR1",    "water", 300,  1,    "same speed as A02; same Re as A06"
      "W03_water_Re300_AR2",    "water", 300,  2,    "same speed as A03"
      "W04_water_Re300_AR4",    "water", 300,  4,    "same speed as A04; same Re as A10"
      "W05_water_Re100_AR0.25", "water", 100,  0.25, ""
      "W06_water_Re100_AR1",    "water", 100,  1,    "same speed as A05 (air, Re 6.7); same Re as A07"
      "W07_water_Re100_AR2",    "water", 100,  2,    ""
      "W08_water_Re100_AR4",    "water", 100,  4,    ""
      "W09_water_Re20_AR1",     "water", 20,   1,    "same Re as A02"
      "W10_water_Re50_AR1",     "water", 50,   1,    "near the onset of shedding"
      "A01_air_Re20_AR0.25",    "air",   300*sameSpeed, 0.25, "same speed as W01"
      "A02_air_Re20_AR1",       "air",   300*sameSpeed, 1,    "same speed as W02; same Re as W09"
      "A03_air_Re20_AR2",       "air",   300*sameSpeed, 2,    "same speed as W03"
      "A04_air_Re20_AR4",       "air",   300*sameSpeed, 4,    "same speed as W04"
      "A05_air_Re6.7_AR1",      "air",   100*sameSpeed, 1,    "same speed as W06"
      "A06_air_Re300_AR1",      "air",   300,  1,    "same Re as W02 (should match it)"
      "A07_air_Re100_AR1",      "air",   100,  1,    "same Re as W06 (should match it)"
      "A08_air_Re150_AR1",      "air",   150,  1,    ""
      "A09_air_Re200_AR1",      "air",   200,  1,    ""
      "A10_air_Re300_AR4",      "air",   300,  4,    "same Re as W04 (should match it)"
    };

    n = size(list, 1);
    T = table();
    for k = 1:n
        [name, fluid, Re, AR, pair] = list{k, :};
        f = fl.(fluid);
        U = Re*f.nu/D;
        dtCfl = 0.8*w/(1.6*U);
        dtVisc = 0.24*w^2/f.nu;
        dt = min(dtCfl, dtVisc);
        cfl = U*dt/w;                           %free-stream cells per step
        ReEff = Re/(1 + Re*(1 - cfl)/(2*ND));   %numerical diffusion ~ U*dx*(1-cfl)/2
        if Re >= 40,     Ts = [150 50 15 12];   %total, spin-up, settle, controller time [D/U]
        elseif Re >= 15, Ts = [80 40 10 10];
        else,            Ts = [50 30 8 8];
        end
        tU = D/U;
        nSteps = ceil(Ts(1)*tU/dt);
        [cdLo, cdMid, cdHi] = cdGuess(AR, ReEff);
        dP = f.rho*U^2*(1 + 20/Re) + 0.5*f.rho*U^2*cdMid*D/H;
        [regime, stLo, stHi] = regimeGuess(AR, ReEff);
        lenCells = round(AR*D/w);
        assert(lenCells >= 2, 'block %s is under 2 cells long', name);

        r = table();
        r.id = k;
        r.name = name;
        r.fluid = fluid;
        r.Re = Re;
        r.AR = AR;
        r.U = U;
        r.Width = w;
        r.Xtiles = xt;
        r.Ytiles = yt;
        r.BlockX = 6*D;
        r.BlockY = (H - D)/2 + w;
        r.BlockLength = AR*D;
        r.BlockHeight = D;
        r.PIn = 2*dP;                           %POut = dP: non-zero, and small enough that
        r.POut = dP;                            %single-precision frames keep the detail
        r.Dt = dt;
        r.NSteps = nSteps;
        r.SaveEvery = max(1, round(nSteps/opts.Frames));
        r.MaxIters = 20000;
        r.Tol = 1e-4*0.5*f.rho*U^2;             %pressure residual, relative to dynamic pressure
        r.U0 = U;
        r.TargetSpeed = U;
        r.ControlUntil = Ts(2)*tU;
        r.ControlTime = Ts(4)*tU;
        r.AvgFrom = (Ts(2) + Ts(3))*tU;
        r.simSeconds = nSteps*dt;
        r.flowThroughs = Ts(1);
        r.CFL = cfl;
        r.viscNumber = f.nu*dt/w^2;
        r.ReEff = ReEff;
        r.estHours = nSteps*opts.SecondsPerStep/3600;
        r.regime = regime;
        r.CdLo = cdLo;  r.CdHi = cdHi;
        r.dragLo = 0.5*f.rho*U^2*D*cdLo;
        r.dragHi = 0.5*f.rho*U^2*D*cdHi;
        r.StLo = stLo;  r.StHi = stHi;
        r.pair = pair;
        T = [T; r]; %#ok<AGROW>
    end

    writetable(T, fullfile(folder, 'tests.csv'));
    writeExpected(T, fullfile(folder, 'EXPECTED.md'), ND, w, xt, yt, opts);
    fprintf('wrote %d tests to %s\n', n, fullfile(folder, 'tests.csv'));
    fprintf('longest run ~%.1f h, total ~%.0f core-hours (at %.1f s/step)\n', ...
            max(T.estHours), sum(T.estHours), opts.SecondsPerStep);
end

function [lo, mid, hi] = cdGuess(AR, Re)
    %rough 2D drag coefficients for rectangles in a channel with 1/8 blockage
    %(square-cylinder results, e.g. Breuer et al. 2000, Sohankar et al. 1998,
    %Sen et al. 2011; flat plates and long rectangles scaled from them)
    ReT = [7 20 50 100 200];
    tab = [4.8 3.0 2.4 2.3 2.4      %AR 0.25 (near a flat plate)
           4.5 2.6 1.9 1.6 1.55     %AR 1    (square)
           4.6 2.6 1.7 1.4 1.35     %AR 2
           5.0 2.8 1.8 1.35 1.2];   %AR 4    (more skin friction)
    ARs = [0.25 1 2 4];
    Rc = min(max(Re, ReT(1)), ReT(end));
    byAR = interp1(log(ReT), tab.', log(Rc)).';
    mid = interp1(log(ARs), byAR, log(min(max(AR, 0.25), 4)));
    lo = 0.75*mid;  hi = 1.3*mid;
end

function [regime, stLo, stHi] = regimeGuess(AR, ReEff)
    %onset of vortex shedding (critical Re) and Strouhal number, rough
    ARs  = [0.25 1 2 4];
    ReC  = [35 50 70 110];     %critical Re: grows as the body gets longer (uncertain for AR 2, 4)
    StC  = [0.15 0.14 0.13 0.13];
    rc = interp1(log(ARs), ReC, log(AR));
    st = interp1(log(ARs), StC, log(AR));
    if ReEff < 0.8*rc
        regime = "steady wake";
        stLo = NaN; stHi = NaN;
    elseif ReEff < 1.25*rc
        regime = "borderline (may or may not shed)";
        stLo = st - 0.03; stHi = st + 0.02;
    else
        regime = "vortex shedding";
        stLo = st - 0.03; stHi = st + 0.03;
    end
end

function writeExpected(T, file, ND, w, xt, yt, opts)
    fid = fopen(file, 'w');
    c = onCleanup(@() fclose(fid));
    p = @(varargin) fprintf(fid, varargin{:});
    p('# Expected values for the supercomputer tests\n\n');
    p('Generated by `makeTests.m` (edit and rerun it to change the tests).\n\n');
    p('## Setup (all tests)\n\n');
    p('- Block: height D = 1 cm across the flow, length AR x D along it. Front face 6D from the inlet, centred in the channel (1 cell high, so the wake can break symmetry).\n');
    p('- Channel: 8D tall x 24D long, slip walls, %d x %d cells of %.3g mm (%d cells across D).\n', xt, yt, 1000*w, ND);
    p('- Flow is driven by a pressure difference. Each run starts from uniform flow at the target speed U, and a controller adjusts the inlet pressure until the inflow is exactly U. Then the pressure is **frozen**, so the averaged part of the run is free.\n');
    p('- Water: rho = 997 kg/m^3, nu = 1.0e-6 m^2/s. Air: rho = 1.225 kg/m^3, nu = 1.5e-5 m^2/s (20 C).\n');
    p('- Re = U D / nu with U = the inflow (bulk) speed. Cd = drag / (0.5 rho U^2 D). St = f D / U, with f = the lift oscillation frequency.\n\n');
    p('## How to read the results\n\n');
    p('1. **Inflow speed** should equal U in the table (the controller sets it) to within a few %%.\n');
    p('2. **Most of the pressure drop is not drag.** solveU holds u = 0 on the inlet face, so fluid appears in the fixed-pressure inlet column at rest, and the pressure drop must accelerate it to U. That costs about rho U^2 per unit height, which is ~10x the block''s drag here. The output prints the pressure push dP x H and this entrance part rho U^2 H. Their difference is roughly the drag at high Re (W02 test: 0.079 - 0.064 = 0.015 vs drag 0.008), and less closely at low Re.\n');
    p('3. **Same Re means the same flow.** Pairs marked "same Re" (W02/A06, W06/A07, W04/A10, W09/A02) should give the same Cd and St, even though one is water and one is air. That''s dynamic similarity. With the same cells per D and CFL, they should match almost exactly.\n');
    p('4. **Same speed, different fluid.** Pairs marked "same speed" have the same block and the same U. Air is 15x more viscous (kinematic), so its Re is 15x lower: **water sheds a vortex street (Re 300) while air has a steady wake (Re 20).**\n');
    p('5. **Aspect ratio:** at the same Re, longer blocks have lower Cd (the flow reattaches along the sides) and need a higher Re to start shedding. Flat plates (AR 0.25) have the highest Cd.\n\n');
    p('## Caveat: effective Reynolds number\n\n');
    p('The semi-Lagrangian advection (solveU) blurs the velocity a little every step, roughly like an extra viscosity of U dx (1 - CFL) / 2. ');
    p('At %d cells across D that makes the flow behave like a lower Re: about Re / (1 + Re (1 - CFL) / (2 x %d)), the `Re_eff` column. ', ND, ND);
    p('Expected regimes and coefficients below use Re_eff. If the Re 100 runs don''t shed, this is why: their Re_eff is close to the onset. A finer grid (`makeTests(CellsAcross=40)`) raises Re_eff a bit, for about 3x the compute.\n\n');
    p('**Check the sign of the shear drag.** get_F_cell computes shear as 2 mu U on the solid cells'' faces, which now hold the no-slip ghost values (u_ghost = -u_fluid). That gives the friction force on the *fluid*, the opposite sign to the pressure force, which is the force on the block. Unless you flip its sign, the total drag is pressure drag minus friction. The output always prints the pressure-only Cd as well. At Re 100-300 friction is a small part; at Re 20 and below it''s sizeable.\n\n');
    p('Coefficient ranges are rough (+-25%%, from 2D rectangular-cylinder studies with similar blockage). AR 2 and 4 values are the least certain. Use them to sanity-check, not as exact answers.\n\n');

    p('## Run settings\n\n');
    p('| id | test | fluid | Re | AR | U [m/s] | dt [s] | steps | sim time [s] | flow-throughs (D/U) | CFL | nu dt/dx^2 | est. hours |\n');
    p('|---|---|---|---|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(T)
        r = T(k, :);
        p('| %d | %s | %s | %.3g | %g | %.4g | %.3g | %d | %.3g | %d | %.2f | %.3f | %.1f |\n', ...
          r.id, r.name, r.fluid, r.Re, r.AR, r.U, r.Dt, r.NSteps, r.simSeconds, r.flowThroughs, ...
          r.CFL, r.viscNumber, r.estHours);
    end
    p('\nHours are a rough upper bound (%.1f s/step; the Mac did 1.5 s/step on this grid, and low-Re steps are usually cheaper).\n\n', opts.SecondsPerStep);

    p('## Expected values\n\n');
    p('| id | test | Re | Re_eff | expected wake | Cd | drag [N/m] | St | pairs with |\n');
    p('|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(T)
        r = T(k, :);
        if isnan(r.StLo), st = "none (steady)"; else, st = sprintf('%.2f-%.2f', r.StLo, r.StHi); end
        p('| %d | %s | %.3g | %.0f | %s | %.2g-%.2g | %.3g-%.3g | %s | %s |\n', ...
          r.id, r.name, r.Re, r.ReEff, r.regime, r.CdLo, r.CdHi, r.dragLo, r.dragHi, st, r.pair);
    end
    p('\nDrag is per metre of depth (the simulation is 2D).\n');
end
