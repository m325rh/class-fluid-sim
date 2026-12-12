function out = runCase(id, mode)
%RUNCASE  run test number id from tests.csv (each job-array task calls this)
%   runCase(3)            full run, saved to results/<test name>/
%   runCase(3, "quick")   2% of the steps, saved to results_quick/<test name>/,
%                         to check that everything works (a few minutes)
    arguments
        id (1,1) double {mustBeInteger, mustBePositive}
        mode string {mustBeMember(mode, ["full", "quick"])} = "full"
    end
    here = fileparts(mfilename('fullpath'));
    addpath(here);
    T = readtable(fullfile(here, 'tests.csv'), 'TextType', 'string');
    r = T(T.id == id, :);
    if height(r) ~= 1
        error('runCase:id', 'no test with id %d in tests.csv (ids %d to %d)', id, min(T.id), max(T.id));
    end

    %use the cores Slurm gave this job (more than ~2 barely helps at this grid size)
    cpus = str2double(getenv('SLURM_CPUS_PER_TASK'));
    if isfinite(cpus) && cpus >= 1, maxNumCompThreads(cpus); end
    [~, host] = system('hostname');
    fprintf('test %d: %s   (%s mode, host %s, %d threads, started %s)\n', id, r.name, mode, ...
            strtrim(host), maxNumCompThreads, string(datetime('now')));

    f = 1;  folder = "results";
    if mode == "quick"
        f = 0.02;  folder = "results_quick";
    end
    nSteps = max(50, round(f*r.NSteps));
    f = nSteps/r.NSteps;                        %scale the run's phases to the shorter run
    tEnd = nSteps*r.Dt;
    if mode == "quick"                          %(the controller keeps its normal, gentle response:
        ctrlUntil = 0.5*tEnd;                   %squeezing it 50x makes it wildly over-react)
        avgFrom = 0.75*tEnd;
    else
        ctrlUntil = r.ControlUntil;
        avgFrom = r.AvgFrom;
    end

    %stop in time to save and render before Slurm's time limit (set by run_tests.sbatch)
    deadline = str2double(getenv('SIM_DEADLINE'));
    if ~isfinite(deadline), deadline = Inf; end
    if isfinite(deadline)
        fprintf('will stop stepping at %s if not done (time limit minus 45 min)\n', ...
                string(datetime(deadline, 'ConvertFrom', 'posixtime', 'TimeZone', 'local')));
    end

    out = runFluidSim( ...
        Name=r.name, Fluid=r.fluid, Width=r.Width, Xtiles=r.Xtiles, Ytiles=r.Ytiles, ...
        BlockX=r.BlockX, BlockY=r.BlockY, BlockLength=r.BlockLength, BlockHeight=r.BlockHeight, ...
        PIn=r.PIn, POut=r.POut, Dt=r.Dt, NSteps=nSteps, ...
        SaveEvery=max(1, round(f*r.SaveEvery)), MaxIters=r.MaxIters, Tol=r.Tol, ...
        U0=r.U0, TargetSpeed=r.TargetSpeed, ControlUntil=ctrlUntil, ...
        ControlTime=r.ControlTime, AvgFrom=avgFrom, ...
        OutFolder=fullfile(here, folder, r.name), Deadline=deadline);

    fprintf('\nexpected (EXPECTED.md): %s, Cd %.2g-%.2g', r.regime, r.CdLo, r.CdHi);
    if ~isnan(r.StLo), fprintf(', St %.2f-%.2f', r.StLo, r.StHi); end
    fprintf('\nfinished %s\n', string(datetime('now')));
end
