function out = runShapeCase(id, mode)
%RUNSHAPECASE  run circle/airfoil test number id from shape_tests.csv (each Slurm task calls this)
%   runShapeCase(3)            full run, saved to results_shapes/<test name>/
%   runShapeCase(3, "quick")   2% of the steps, saved to results_shapes_quick/<test name>/
    arguments
        id (1,1) double {mustBeInteger, mustBePositive}
        mode string {mustBeMember(mode, ["full", "quick"])} = "full"
    end
    here = fileparts(mfilename('fullpath'));
    addpath(here);
    T = readtable(fullfile(here, 'shape_tests.csv'), 'TextType', 'string');
    r = T(T.id == id, :);
    if height(r) ~= 1
        error('runShapeCase:id', 'no test with id %d in shape_tests.csv (ids %d to %d)', id, min(T.id), max(T.id));
    end

    cpus = str2double(getenv('SLURM_CPUS_PER_TASK'));
    if isfinite(cpus) && cpus >= 1, maxNumCompThreads(cpus); end
    [~, host] = system('hostname');
    fprintf('test %d: %s   (%s mode, host %s, %d threads, started %s)\n', id, r.name, mode, ...
            strtrim(host), maxNumCompThreads, string(datetime('now')));
    fprintf('  %s, Re %g (Re_eff ~%.0f), expected: %s\n', r.shape, r.Re, r.ReEff, r.figRegime);

    solid = shapeMask(r.shape, r.Xtiles, r.Ytiles, r.Width, r.X0, r.Y0, Size=r.RefLength, AoA=r.AoA);

    f = 1;  folder = "results_shapes";
    if mode == "quick"
        f = 0.02;  folder = "results_shapes_quick";
    end
    nSteps = max(50, round(f*r.NSteps));
    f = nSteps/r.NSteps;
    tEnd = nSteps*r.Dt;
    if mode == "quick"
        ctrlUntil = 0.5*tEnd;  avgFrom = 0.75*tEnd;
    else
        ctrlUntil = r.ControlUntil;  avgFrom = r.AvgFrom;
    end

    deadline = str2double(getenv('SIM_DEADLINE'));
    if ~isfinite(deadline), deadline = Inf; end
    if isfinite(deadline)
        fprintf('will stop stepping at %s if not done (leaves time to save and render)\n', ...
                string(datetime(deadline, 'ConvertFrom', 'posixtime', 'TimeZone', 'local')));
    end

    out = runFluidSim( ...
        Name=r.name, Fluid=r.fluid, Width=r.Width, Xtiles=r.Xtiles, Ytiles=r.Ytiles, ...
        Solid=solid, RefLength=r.RefLength, ...
        PIn=r.PIn, POut=r.POut, Dt=r.Dt, NSteps=nSteps, ...
        SaveEvery=max(1, round(f*r.SaveEvery)), MaxIters=r.MaxIters, Tol=r.Tol, ...
        U0=r.U0, TargetSpeed=r.TargetSpeed, ControlUntil=ctrlUntil, ...
        ControlTime=r.ControlTime, AvgFrom=avgFrom, Vorticity=true, ...
        OutFolder=fullfile(here, folder, r.name), Deadline=deadline);

    fprintf('\nexpected (SHAPES_EXPECTED.md): %s; Cd %.2g-%.2g, Cl %.2f to %.2f', ...
            r.figRegime, r.CdLo, r.CdHi, r.ClLo, r.ClHi);
    if ~isnan(r.StLo), fprintf(', St %.2f-%.2f', r.StLo, r.StHi); end
    fprintf('\nfinished %s\n', string(datetime('now')));
end
