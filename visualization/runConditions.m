function [slip, solidSlip] = runConditions(hist)
%RUNCONDITIONS  the wall and solid boundary conditions a run was made with
%   [slip, solidSlip] = runConditions(hist)
%   read from hist.slip and hist.solidSlip, which sim_main saves with
%       hist.slip=slip;
%       hist.solidSlip=solidSlip;
%   missing fields: walls default to free slip, solids to the same as the walls
%   (with a warning if the run has solids, since the smooth colour next to a
%   solid depends on it)
    slip = ~isfield(hist, 'slip') || hist.slip;
    if isfield(hist, 'solidSlip')
        solidSlip = hist.solidSlip;
    elseif isfield(hist, 'solidslip')
        solidSlip = hist.solidslip;
    else
        solidSlip = slip;
        if isfield(hist, 'solid') && any(hist.solid(:))
            warning('runConditions:noSolidSlip', ...
                ['hist.solidSlip not saved: drawing solids as slip = %d. ' ...
                 'Add hist.solidSlip=solidSlip; in sim_main to use the run''s setting.'], solidSlip);
        end
    end
end
