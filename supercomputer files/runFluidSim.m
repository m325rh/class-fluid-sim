function [out, hist] = runFluidSim(opts)
%RUNFLUIDSIM  the channel-flow simulation from full_sim_script.m, as a function
%   [out, hist] = runFluidSim(Name=Value, ...)    hist = the saved frames, as in full_sim_script.m
%
%   Runs the same time step as sim_main.mlx (solveU -> enforce_internal_U ->
%   getA -> enforce_internal_U -> solvePressure -> pressure correction ->
%   enforce_internal_U -> solveInk -> get_F_cell), using the
%   course files in the project folder. What this adds:
%     - every setting is a Name=Value argument (defaults = full_sim_script.m,
%       except air's viscosity, see Fluid below)
%     - optional uniform starting flow (U0) and an optional spin-up controller
%       (TargetSpeed) that adjusts the inlet pressure until the inflow reaches
%       the target speed, then FREEZES it so the rest of the run is free
%     - prints fluid speed, Reynolds number, drag, Cd, lift and Strouhal number
%       averaged over the steady part of the run
%     - saves pressure_quiver, velocity_quiver and force_quiver videos and
%       results.mat / results.csv to OutFolder
%
%   Examples
%     runFluidSim()                                  %full_sim_script.m (air, nu = 1.5e-5)
%     runFluidSim(Fluid="water", NSteps=200, Render=false)
%     runFluidSim(Name="sq", Width=1e-3, Xtiles=300, Ytiles=100, ...
%                 BlockX=0.06, BlockY=0.045, BlockLength=0.01, BlockHeight=0.01, ...
%                 Fluid="water", U0=0.02, TargetSpeed=0.02, ControlUntil=20, ...
%                 Dt=0.02, NSteps=3000, OutFolder="results/sq")
%
%   Geometry: the channel is Xtiles x Ytiles cells of side Width [m]; flow
%   goes left to right, pushed by the pressure difference PIn - POut held on
%   the first and last columns. The rectangle's lower-left corner is at
%   (BlockX, BlockY) [m], BlockLength along the flow, BlockHeight across it;
%   it is snapped to whole cells and must be at least 2 cells thick.

    arguments
        opts.Name string = "run"
        %fluid: "air" (rho 1.225, nu 1.5e-5 at 20 C) or "water" (rho 997, nu 1e-6);
        %Rho / Nu override. full_sim_script.m used air with nu = 1e-5 (pass Nu=1e-5)
        opts.Fluid string {mustBeMember(opts.Fluid, ["air", "water"])} = "air"
        opts.Rho = []                   %[kg/m^3]
        opts.Nu = []                    %[m^2/s]
        %grid and block (defaults: full_sim_script.m, solid(40:60, 37:43))
        opts.Width (1,1) double {mustBePositive} = 0.1   %cell side [m]
        opts.Xtiles (1,1) double {mustBeInteger, mustBePositive} = 150
        opts.Ytiles (1,1) double {mustBeInteger, mustBePositive} = 80
        opts.BlockX (1,1) double = 3.9          %[m] left edge
        opts.BlockY (1,1) double = 3.6          %[m] bottom edge
        opts.BlockLength (1,1) double = 2.1     %[m] along the flow (x)
        opts.BlockHeight (1,1) double = 0.7     %[m] across the flow (y)
        %any other shape: a logical (Xtiles x Ytiles) mask, used instead of the block
        %(see shapeMask.m). Every row and column of it must be at least 2 cells thick
        opts.Solid = []
        opts.RefLength = []                     %[m] length for Re, Cd, Cl, St (default: height across the flow)
        %boundaries: both must be non-zero (solvePressure fixes cells where P_set ~= 0)
        opts.PIn (1,1) double = 150             %[Pa]
        opts.POut (1,1) double = 100            %[Pa]
        opts.Slip (1,1) logical = true          %walls
        opts.SolidSlip (1,1) logical = false    %the block
        %time stepping and pressure solver
        opts.Dt (1,1) double {mustBePositive} = 0.01
        opts.NSteps (1,1) double {mustBeInteger, mustBePositive} = 1500
        opts.MaxIters (1,1) double {mustBeInteger, mustBePositive} = 2000
        opts.Tol (1,1) double {mustBePositive} = 1e-6
        opts.SaveEvery (1,1) double {mustBeInteger, mustBePositive} = 10
        %starting flow and spin-up
        opts.U0 (1,1) double = 0                %[m/s] uniform starting speed (0 = at rest)
        opts.TargetSpeed = []                   %[m/s] steer the inflow to this speed, then freeze PIn
        opts.ControlUntil = []                  %[s] when to freeze PIn (default: 40% of the run)
        opts.ControlTime = []                   %[s] controller response time (default: 15 D/U)
        %results
        opts.AvgFrom = []                       %[s] start of the averaging window (default: last 25%)
        opts.EnforceAfterAdvect (1,1) logical = true   %enforce_internal_U right after solveU too
        opts.Ink (1,1) logical = false          %ink is passive (D = 0): it never changes the flow
        opts.Render (1,1) logical = true
        opts.Vorticity (1,1) logical = false    %also render vorticity.avi and streamlines.png (first)
        opts.OutFolder string = ""              %default: ./results/<Name>
        opts.ProgressEvery (1,1) double = 60    %[s of wall time] between progress lines
        %safety on the cluster: stop stepping at this time (POSIX seconds, from runCase /
        %the sbatch time limit) and still save results and render what was simulated
        opts.Deadline (1,1) double = Inf
        opts.CheckpointEvery (1,1) double = 1800   %[s of wall time] save checkpoint.mat (history so far)
    end

    here = fileparts(mfilename('fullpath'));
    root = fileparts(here);                     %project folder: solveU, getA, ...
    addpath(root);
    addpath(fullfile(root, 'visualization'));

    %% setup (as full_sim_script.m)
    switch opts.Fluid
        case "air",   rho = 1.225; nu = 1.5e-5;
        case "water", rho = 997;   nu = 1e-6;
    end
    if ~isempty(opts.Rho), rho = opts.Rho; end
    if ~isempty(opts.Nu),  nu = opts.Nu;   end
    width = opts.Width;
    xtiles = opts.Xtiles;
    ytiles = opts.Ytiles;
    mu = rho*nu;
    dt = opts.Dt;
    slip = opts.Slip;
    D = 0;                                      %ink diffusion: view only velocity motion

    if ~isempty(opts.Solid)
        solid = logical(opts.Solid);
        if ~isequal(size(solid), [xtiles ytiles])
            error('runFluidSim:solid', 'Solid must be %d x %d (Xtiles x Ytiles)', xtiles, ytiles);
        end
        thin = thinRuns(solid);
        if thin > 0
            error('runFluidSim:thin', ['Solid has %d places only 1 cell thick in a row or column ' ...
                  '(enforce_internal_U needs at least 2): use shapeMask, which thickens them'], thin);
        end
        i1 = find(any(solid, 2), 1);  i2 = find(any(solid, 2), 1, 'last');
        j1 = find(any(solid, 1), 1);  j2 = find(any(solid, 1), 1, 'last');
    else
        i1 = round(opts.BlockX/width) + 1;
        i2 = round((opts.BlockX + opts.BlockLength)/width);
        j1 = round(opts.BlockY/width) + 1;
        j2 = round((opts.BlockY + opts.BlockHeight)/width);
    end
    if isempty(i1) || i1 < 3 || j1 < 3 || i2 > xtiles - 2 || j2 > ytiles - 2 || i2 - i1 < 1 || j2 - j1 < 1
        error('runFluidSim:block', ['block cells x %d:%d, y %d:%d: it must be at least 2 cells ' ...
              'thick and at least 2 cells from every edge (grid %d x %d)'], i1, i2, j1, j2, xtiles, ytiles);
    end
    if isempty(opts.Solid)
        solid = false(xtiles, ytiles);
        solid(i1:i2, j1:j2) = true;
    end
    solidSlip = opts.SolidSlip;
    blockD = (j2 - j1 + 1)*width;               %size across the flow (Re length)
    blockL = (i2 - i1 + 1)*width;
    if ~isempty(opts.RefLength), blockD = opts.RefLength; end

    maxIters = opts.MaxIters;
    tol = opts.Tol;
    nSteps = opts.NSteps;
    saveEvery = opts.SaveEvery;

    if opts.PIn == 0 || opts.POut == 0
        error('runFluidSim:zeroPressure', 'PIn and POut must be non-zero (solvePressure only fixes P_set ~= 0).');
    end
    P_set = zeros(xtiles, ytiles);
    P_set(1, :) = opts.PIn;
    P_set(end, :) = opts.POut;

    outFolder = opts.OutFolder;
    if outFolder == "", outFolder = fullfile(pwd, "results", opts.Name); end
    if ~startsWith(outFolder, ["/", "\", "~"]) && ~contains(outFolder, ":")
        outFolder = fullfile(pwd, outFolder);
    end
    if ~isfolder(outFolder), mkdir(outFolder); end

    %spin-up controller (only changes P_set(1,:), the inlet pressure)
    control = ~isempty(opts.TargetSpeed);
    tEnd = nSteps*dt;
    if control
        Ut = opts.TargetSpeed;
        tCtrl = opts.ControlUntil;   if isempty(tCtrl), tCtrl = 0.4*tEnd; end
        tauC = opts.ControlTime;     if isempty(tauC), tauC = 15*blockD/Ut; end
        Lch = (xtiles - 1)*width;              %fluid between the fixed-pressure columns
        dP0 = opts.PIn - opts.POut;            %feed-forward guess
        integ = 0;
        dPlog = zeros(1, nSteps);
    end
    avgFrom = opts.AvgFrom;  if isempty(avgFrom), avgFrom = 0.75*tEnd; end

    iProbe = max(2, round(i1/2));              %inflow probe: halfway from the inlet to the block

    fprintf('\n==== %s: %s, grid %d x %d, cell %.3g m, block %.3g x %.3g m (%d x %d cells)\n', ...
            opts.Name, opts.Fluid, xtiles, ytiles, width, blockL, blockD, i2-i1+1, j2-j1+1);
    Uguess = max([abs(opts.U0), opts.TargetSpeed, 0]);
    if Uguess > 0
        fprintf('     dt %.3g s, %d steps (%.3g s), CFL at U0/target %.2f (keep <~1 at the fastest point), nu*dt/dx^2 %.3g (<0.25)\n', ...
                dt, nSteps, tEnd, Uguess*dt/width, nu*dt/width^2);
    else
        fprintf('     dt %.3g s, %d steps (%.3g s), nu*dt/dx^2 %.3g (<0.25)\n', dt, nSteps, tEnd, nu*dt/width^2);
    end
    if nu*dt/width^2 > 0.25
        warning('runFluidSim:viscous', 'nu*dt/width^2 = %.3g > 0.25: the viscous step in getA is unstable.', nu*dt/width^2);
    end

    %% initial conditions (as sim_main.mlx, plus an optional uniform flow)
    U = zeros(xtiles+1, ytiles+1, 2);
    U(:, 1:end-1, 1) = opts.U0;
    U = enforce_internal_U(U, solid, solidSlip);   %surface faces 0, inside faces = no-slip ghosts
    P = zeros(xtiles, ytiles);
    INK = zeros(xtiles+1, ytiles+1, 3);

    nFrames = floor(nSteps/saveEvery) + 1;
    hist.U = zeros([size(U) nFrames], 'single');
    hist.P = zeros([size(P) nFrames], 'single');
    hist.F_pressure = zeros([size(P), 2, nFrames], 'single');
    hist.F_shear = zeros([size(P), 2, nFrames], 'single');
    hist.t = zeros(1, nFrames);
    hist.maxDiv = zeros(1, nFrames);
    hist.width = width;
    hist.solid = solid;
    hist.solidSlip = solidSlip;
    hist.slip = slip;
    hist.nu = nu;
    if opts.Ink
        hist.INK = zeros([size(INK) nFrames], 'single');
    end
    hist.U(:,:,:,1) = U;
    frame = 1;

    %per-step records (cheap): net force on the block and inflow speed
    tStep = (1:nSteps)*dt;
    dragS = NaN(1, nSteps);
    liftS = NaN(1, nSteps);
    dragPS = NaN(1, nSteps);
    uinS = NaN(1, nSteps);
    lastStep = 0;
    blewUp = false;
    stoppedEarly = false;
    stopAfter = opts.Deadline - posixtime(datetime('now'));   %[s of wall time] from now
    tCheck = 0;
    fluidCells = ~solid & ~(P_set ~= 0);       %divergence check: fluid only, not the fixed-pressure columns
    fluidDiv = zeros(1, nFrames);
    t0 = tic;
    tLast = 0;

    %% time loop (the body is sim_main.mlx's)
    for step = 1:nSteps

        if control && step*dt <= tCtrl
            %PI controller on the inlet pressure: critically damped with time tauC
            e = Ut - mean(U(iProbe, 1:ytiles, 1));
            integ = integ + e*dt;
            dP = dP0 + rho*Lch*(2*e/tauC + integ/tauC^2);
            P_set(1, :) = opts.POut + dP;
            dPlog(step) = dP;
        elseif control && step*dt > tCtrl && step > 1 && (step-1)*dt <= tCtrl
            %freeze: average inlet pressure over the last 2 controller times,
            %so the shedding wobble isn't frozen in
            k = tStep <= tCtrl & tStep > tCtrl - 2*tauC;
            dPfrozen = mean(dPlog(k));
            if ~isfinite(dPfrozen), dPfrozen = dP0; end
            P_set(1, :) = opts.POut + dPfrozen;
            fprintf('  t = %.4g s: inlet pressure frozen at POut + %.4g Pa\n', step*dt, dPfrozen);
        end
        if control && step*dt > tCtrl, dPlog(step) = P_set(1,1) - opts.POut; end

        U = solveU(U, width, dt, slip, solid, solidSlip);
        if opts.EnforceAfterAdvect               %solveU rewrites the solid's faces: restore the
            U = enforce_internal_U(U, solid, solidSlip);   %ghosts before getA's Laplacian reads them
        end
        F = zeros(size(U));

        %apply viscosity and external forces
        U = U + dt*getA(F, U, width, rho, nu, slip);
        %solve pressure
        U=enforce_internal_U(U, solid, solidSlip);

        P = solvePressure(P, U, rho, width, dt, maxIters, solid, tol, P_set);
        %apply pressures
        U(2:end-1,1:end-1,1) = U(2:end-1,1:end-1,1) - dt/rho*(P(2:end,:)-P(1:end-1,:))/width;
        U(1:end-1,2:end-1,2) = U(1:end-1,2:end-1,2) - dt/rho*(P(:,2:end)-P(:,1:end-1))/width;

        U=enforce_internal_U(U, solid, solidSlip);

        %Update ink
        if opts.Ink
            if(mod(step, 100)==0)
                INK(3, 13:14, 1)=1000;
            end
            INK=solveInk(INK, U, width, D, dt, slip, solid, solidSlip);
        end

        %record forces
        [F_pressure, F_shear] = get_F_cell(P, U, width, solid, mu);

        dragPS(step) = sum(F_pressure(:,:,1), 'all');
        dragS(step) = dragPS(step) + sum(F_shear(:,:,1), 'all');
        liftS(step) = sum(F_pressure(:,:,2) + F_shear(:,:,2), 'all');
        uinS(step) = mean(U(iProbe, 1:ytiles, 1));
        lastStep = step;

        %record for playback
        if mod(step, saveEvery)==0
            frame=frame+1;
            hist.U(:,:,:,frame)=U;
            hist.P(:,:,frame)=P;
            if opts.Ink, hist.INK(:,:,:,frame)=INK; end
            hist.F_pressure(:,:,:,frame) = F_pressure;
            hist.F_shear(:,:,:,frame) = F_shear;
            hist.t(frame)=step*dt;
            divU=(U(2:end,1:end-1,1)-U(1:end-1,1:end-1,1)+U(1:end-1,2:end,2)-U(1:end-1,1:end-1,2))/width;
            if mean(divU(min(20,end):min(30,end), min(5,end):min(20,end)), 'all')>1
                disp("Divergance too high, terminating run")
                break;
            end
            hist.maxDiv(frame)=max(abs(divU(:)));
            fluidDiv(frame) = max(abs(divU(fluidCells)));
        end

        if ~isfinite(uinS(step)) || ~isfinite(dragS(step))
            fprintf(2, '  step %d (t = %.4g s): the simulation blew up (NaN/Inf), stopping\n', step, step*dt);
            blewUp = true;
            break
        end

        if toc(t0) > stopAfter
            fprintf(2, ['  step %d (t = %.4g s): stopping early, close to the job''s time limit; ' ...
                        'saving results and rendering what was simulated\n'], step, step*dt);
            stoppedEarly = true;
            break
        end
        if toc(t0) - tCheck > opts.CheckpointEvery
            tCheck = toc(t0);
            checkpoint = struct('step', step, 't', tStep(1:step), 'drag', dragS(1:step), ...
                                'lift', liftS(1:step), 'inflow', uinS(1:step));
            save(fullfile(outFolder, 'checkpoint.mat'), 'checkpoint', 'opts');
        end

        if toc(t0) - tLast > opts.ProgressEvery || step == nSteps
            tLast = toc(t0);
            fprintf('  step %6d/%d  t = %8.4g s  inflow %.4g m/s  drag %.4g N/m  (%.0f s elapsed, ~%.0f s left)\n', ...
                    step, nSteps, step*dt, uinS(step), dragS(step), tLast, tLast/step*(nSteps - step));
        end
    end
    wall = toc(t0);

    %drop unused frames if the run stopped early
    hist = trimHist(hist, frame);
    fluidDiv = fluidDiv(1:frame);

    %% results over the steady window
    out = struct();
    out.name = opts.Name;
    out.fluid = opts.Fluid;
    out.rho = rho;
    out.nu = nu;
    out.width = width;
    out.blockD = blockD;
    out.blockL = blockL;
    out.aspect = blockL/blockD;
    out.dt = dt;
    out.steps = lastStep;
    out.blewUp = blewUp;
    out.stoppedEarly = stoppedEarly;
    out.wallSeconds = wall;

    win = (1:nSteps) <= lastStep & tStep >= avgFrom;
    if nnz(win) < 10
        win = (1:nSteps) <= lastStep & (1:nSteps) > floor(0.75*lastStep);   %run ended early: last quarter
    end
    tw = tStep(win);
    out.avgFrom = tw(1);
    out.avgTo = tw(end);
    out.speed = mean(uinS(win));                %inflow speed (fluid speed far upstream)
    out.Re = out.speed*blockD/nu;
    out.drag = mean(dragS(win));                %[N/m] per metre of depth
    out.dragMedian = median(dragS(win));
    out.dragPressure = mean(dragPS(win));
    q = 0.5*rho*out.speed^2;
    out.Cd = out.drag/(q*blockD);
    out.CdPressure = out.dragPressure/(q*blockD);   %without get_F_cell's shear term
    out.CdShearFlipped = (2*out.dragPressure - out.drag)/(q*blockD);   %pressure + shear with its sign flipped
    out.liftMean = mean(liftS(win));
    out.liftRms = std(liftS(win));
    out.ClMean = out.liftMean/(q*blockD);
    out.ClRms = out.liftRms/(q*blockD);
    out.shedding = out.ClRms > 0.02;
    [out.St, out.periods] = strouhal(tw, liftS(win), blockD, out.speed);
    half = tw < (tw(1) + tw(end))/2;
    s = uinS(win);
    out.speedDrift = (mean(s(~half)) - mean(s(half)))/out.speed;   %change across the window
    out.steady = abs(out.speedDrift) < 0.02;
    dPend = P_set(1,1) - opts.POut;
    out.deltaP = dPend;
    out.dragMomentum = dPend*ytiles*width;      %pressure push on the fluid = drag, if steady
    out.maxDivNorm = max([fluidDiv(hist.t >= out.avgFrom) 0])*width/max(out.speed, eps);
    onFluid = getU_edges(zeros(size(U)), solid) == 0;   %leave out the block's faces (ghost values)
    out.cflMax = 0;
    for k = 1:size(hist.U, 4)
        Uk = hist.U(:,:,:,k);
        out.cflMax = max(out.cflMax, max(abs(Uk(onFluid)))*dt/width);
    end

    fprintf('\n---- results: %s (%s), averaged over t = %.4g to %.4g s ----\n', ...
            opts.Name, opts.Fluid, out.avgFrom, out.avgTo);
    fprintf('  fluid speed (inflow)   U    = %.4g m/s\n', out.speed);
    fprintf('  Reynolds number        Re   = U*D/nu = %.4g   (D = %.3g m, nu = %.3g m^2/s)\n', out.Re, blockD, nu);
    fprintf('  drag                   F_D  = %.4g N/m  (median %.4g, pressure part %.4g)\n', out.drag, out.dragMedian, out.dragPressure);
    fprintf('  drag coefficient       Cd   = %.3g  (pressure part only: %.3g)\n', out.Cd, out.CdPressure);
    fprintf('  (if the shear force is the force on the fluid, the drag on the body is Cd = %.3g)\n', out.CdShearFlipped);
    fprintf('  lift                   mean %.3g N/m, rms %.3g N/m  (Cl = %.3g, Cl_rms = %.3g)\n', out.liftMean, out.liftRms, out.ClMean, out.ClRms);
    if out.shedding && isfinite(out.St)
        fprintf('  vortex shedding        yes, Strouhal St = f*D/U = %.3g  (%.1f periods in the window)\n', out.St, out.periods);
    elseif out.shedding
        fprintf('  vortex shedding        lift oscillates, but too few periods to measure St\n');
    else
        fprintf('  vortex shedding        no (steady wake)\n');
    end
    fprintf('  steady over window     %s (inflow speed changed %+.1f%% across it)\n', yesNo(out.steady), 100*out.speedDrift);
    out.entranceLoss = rho*out.speed^2*ytiles*width;
    fprintf('  pressure push dP*H = %.4g N/m: ~%.4g accelerates fluid entering at the inlet column (rho U^2 H), the rest is drag and other losses\n', ...
            out.dragMomentum, out.entranceLoss);
    fprintf('  max CFL %.2f, max |div u|*dx/U in fluid %.2g, wall time %.0f s\n', out.cflMax, out.maxDivNorm, wall);
    if blewUp, fprintf(2, '  WARNING: the run blew up; results are from before it did\n'); end
    if stoppedEarly
        fprintf(2, '  WARNING: stopped early at step %d of %d (time limit); averaged over t = %.4g to %.4g s\n', ...
                lastStep, nSteps, out.avgFrom, out.avgTo);
    end

    series.t = tStep(1:lastStep);
    series.drag = dragS(1:lastStep);
    series.lift = liftS(1:lastStep);
    series.inflow = uinS(1:lastStep);
    if control, series.deltaP = dPlog(1:lastStep); end
    save(fullfile(outFolder, 'results.mat'), 'out', 'series', 'opts');
    writetable(struct2table(rmfield(out, {})), fullfile(outFolder, 'results.csv'));

    %% videos
    if opts.Render
        upsample = max(1, ceil(1300/xtiles));   %about one smooth sample per screen pixel
        vids = { ...
            @() videoPressureQuiver(hist, FileName=fullfile(outFolder, "pressure_quiver"), Player="none"), ...
            @() videoVelocityQuiver(hist, FileName=fullfile(outFolder, "velocity_quiver"), ScaleArrows=true, ...
                                    Upsample=upsample, Player="none"), ...
            @() videoForceQuiver(hist, FileName=fullfile(outFolder, "force_quiver"), ForceType="pressure", ...
                                 Upsample=upsample, Player="none")};
        if opts.Vorticity
            vids = [{@() videoVorticity(hist, FileName=fullfile(outFolder, "vorticity"), Player="none"), ...
                     @() plotStreamlines(hist, File=fullfile(outFolder, "streamlines.png"))}, vids];
        end
        for k = 1:numel(vids)
            try
                vids{k}();
            catch err
                fprintf(2, '  video %d failed: %s\n', k, err.message);
            end
        end
    end
    fprintf('  saved to %s\n', outFolder);
end

function hist = trimHist(hist, frame)
    hist.U = hist.U(:,:,:,1:frame);
    hist.P = hist.P(:,:,1:frame);
    hist.F_pressure = hist.F_pressure(:,:,:,1:frame);
    hist.F_shear = hist.F_shear(:,:,:,1:frame);
    hist.t = hist.t(1:frame);
    hist.maxDiv = hist.maxDiv(1:frame);
    if isfield(hist, 'INK'), hist.INK = hist.INK(:,:,:,1:frame); end
end

function [St, periods] = strouhal(t, lift, D, U)
    %dominant lift frequency in the window -> St = f D / U
    St = NaN; periods = 0;
    if numel(t) < 16 || U <= 0, return; end
    y = lift(:) - mean(lift);
    y = detrend(y);
    n = numel(y);
    nfft = 2^nextpow2(8*n);                     %zero-pad for a finer frequency grid
    win = 0.5 - 0.5*cos(2*pi*(0:n-1)'/(n-1));   %Hann window (no toolbox needed)
    Y = abs(fft(y.*win, nfft));
    f = (0:nfft-1)'/(nfft*(t(2) - t(1)));
    keep = f > 1.5/(t(end) - t(1)) & f < 0.5/(t(2) - t(1));   %at least 1.5 periods in the window
    if ~any(keep), return; end
    [~, k] = max(Y.*keep);
    St = f(k)*D/U;
    periods = f(k)*(t(end) - t(1));
end

function n = thinRuns(solid)
    %solid cells with no solid neighbour along x, or none along y
    s = double(solid);
    lr = [zeros(1, size(s,2)); s(1:end-1,:)] + [s(2:end,:); zeros(1, size(s,2))];
    ud = [zeros(size(s,1), 1), s(:,1:end-1)] + [s(:,2:end), zeros(size(s,1), 1)];
    n = nnz(solid & (lr == 0 | ud == 0));
end

function s = yesNo(b)
    if b, s = 'yes'; else, s = 'no'; end
end
