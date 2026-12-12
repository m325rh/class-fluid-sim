function S = collectResults(folder)
%COLLECTRESULTS  gather every finished test into one table, next to its expected values
%   S = collectResults()               reads results/*/results.mat
%   S = collectResults("results_quick")
%   S = collectResults("results_shapes")   circles/airfoils: checked against shape_tests.csv
%   writes <folder>/summary.csv and <folder>/summary.md, and prints the table.
%   The check columns compare against tests.csv (see EXPECTED.md):
%     speedOK   inflow within 5% of the target U
%     wakeOK    shedding / steady as expected (borderline counts as OK either way)
%     CdOK, StOK inside the rough expected range
    arguments
        folder string = "results"
    end
    here = fileparts(mfilename('fullpath'));
    if ~startsWith(folder, ["/", "~"]), folder = fullfile(here, folder); end
    testsFile = 'tests.csv';
    if contains(folder, "shapes"), testsFile = 'shape_tests.csv'; end
    T = readtable(fullfile(here, testsFile), 'TextType', 'string');

    S = table();
    for k = 1:height(T)
        file = fullfile(folder, T.name(k), 'results.mat');
        if ~isfile(file), continue; end
        o = load(file).out;
        e = T(k, :);
        r = table();
        r.id = e.id;
        r.name = e.name;
        r.fluid = e.fluid;
        r.AR = e.AR;
        r.ReTarget = e.Re;
        r.Re = o.Re;
        r.speed = o.speed;
        r.drag = o.drag;
        r.dragMomentum = o.dragMomentum;
        r.Cd = o.Cd;
        r.CdPressure = o.CdPressure;
        r.ClRms = o.ClRms;
        r.Cl = NaN;  r.CdShearFlipped = NaN;
        if isfield(o, 'ClMean'), r.Cl = o.ClMean; r.CdShearFlipped = o.CdShearFlipped; end
        r.shedding = o.shedding;
        r.St = o.St;
        r.steady = o.steady;
        r.blewUp = o.blewUp;
        r.stoppedEarly = isfield(o, 'stoppedEarly') && o.stoppedEarly;
        r.hours = o.wallSeconds/3600;
        r.speedOK = abs(o.speed/e.U - 1) < 0.05;
        if contains(e.regime, "borderline")
            r.wakeOK = true;
        else
            r.wakeOK = o.shedding == (e.regime == "vortex shedding");
        end
        r.CdOK = o.Cd >= e.CdLo && o.Cd <= e.CdHi;
        if ismember('ClLo', T.Properties.VariableNames)   %shapes: flipped-shear Cd also counts, and check Cl
            r.CdOK = r.CdOK || (r.CdShearFlipped >= e.CdLo && r.CdShearFlipped <= e.CdHi);
            r.ClOK = r.Cl >= e.ClLo && r.Cl <= e.ClHi;
        else
            r.ClOK = true;
        end
        if isnan(e.StLo) || ~o.shedding
            r.StOK = ~o.shedding || isnan(e.StLo);
        else
            r.StOK = o.St >= e.StLo && o.St <= e.StHi;
        end
        r.expected = e.regime;
        S = [S; r]; %#ok<AGROW>
    end
    if isempty(S)
        fprintf('no finished tests in %s yet\n', folder);
        return
    end
    writetable(S, fullfile(folder, 'summary.csv'));

    fid = fopen(fullfile(folder, 'summary.md'), 'w');
    fprintf(fid, '| id | test | Re | U [m/s] | drag [N/m] | dP*H [N/m] | Cd | Cd pressure | Cd shear flipped | Cl | St | wake | expected | checks |\n');
    fprintf(fid, '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n');
    for k = 1:height(S)
        r = S(k, :);
        fprintf(fid, '| %d | %s | %.3g | %.4g | %.4g | %.4g | %.3g | %.3g | %.3g | %.3g | %s | %s | %s | %s |\n', ...
            r.id, r.name, r.Re, r.speed, r.drag, r.dragMomentum, r.Cd, r.CdPressure, r.CdShearFlipped, r.Cl, stText(r), ...
            wakeText(r), r.expected, checkText(r));
    end
    fclose(fid);

    fprintf('%-24s %7s %9s %9s %9s %6s %6s %6s %6s %6s  %-9s %s\n', 'test', 'Re', 'U [m/s]', 'drag', 'dP*H', 'Cd', 'Cd_p', 'Cd_flip', 'Cl', 'St', 'wake', 'checks');
    for k = 1:height(S)
        r = S(k, :);
        fprintf('%-24s %7.3g %9.4g %9.4g %9.4g %6.3g %6.3g %6.3g %6.3g %6s  %-9s %s\n', r.name, r.Re, r.speed, ...
                r.drag, r.dragMomentum, r.Cd, r.CdPressure, r.CdShearFlipped, r.Cl, stText(r), wakeText(r), checkText(r));
    end
    fprintf('\n%d of %d tests finished; saved %s and summary.md\n', height(S), height(T), ...
            fullfile(folder, 'summary.csv'));
end

function s = stText(r)
    if r.shedding && isfinite(r.St), s = sprintf('%.3f', r.St); else, s = '-'; end
end

function s = wakeText(r)
    if r.blewUp, s = 'BLEW UP'; elseif r.shedding, s = 'shedding'; else, s = 'steady'; end
end

function s = checkText(r)
    names = ["speed", "wake", "Cd", "St", "Cl"];
    ok = [r.speedOK, r.wakeOK, r.CdOK, r.StOK, r.ClOK];
    if all(ok), s = 'all OK'; else, s = char("check " + strjoin(names(~ok), ", ")); end
    if ~r.steady, s = [s ' (not steady)']; end
    if r.stoppedEarly, s = [s ' (STOPPED EARLY: time limit)']; end
end
