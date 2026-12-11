function bad = checkBlowUp(hist, frames)
%CHECKBLOWUP  find frames where the simulation has blown up (NaN or Inf values)
%   bad = checkBlowUp(hist, frames)    one logical per frame
%   an unstable step (e.g. viscosity nu*dt/width^2 above 0.25) grows without
%   bound, then turns into Inf and NaN. Prints a warning naming the first bad
%   frame; the videos leave those frames out of their colour scales, paint NaN
%   in magenta and say so in the title.
    bad = false(size(frames));
    for n = 1:numel(frames)
        f = frames(n);
        U = hist.U(:,:,:,f);
        bad(n) = ~all(isfinite(U(:)));
        if ~bad(n) && isfield(hist, 'P')
            P = hist.P(:,:,f);
            bad(n) = ~all(isfinite(P(:)));
        end
    end
    if any(bad)
        first = frames(find(bad, 1));
        msg = sprintf(['the simulation blew up: NaN/Inf from t = %.3g s (%d of %d frames). ' ...
                       'Those frames show NaN in magenta.'], hist.t(first), nnz(bad), numel(bad));
        if isfield(hist, 'width') && evalin('base', 'exist(''nu'',''var'') && exist(''dt'',''var'')')
            nu = evalin('base', 'nu');  dt = evalin('base', 'dt');
            d = nu*dt/hist.width^2;
            if d > 0.25
                msg = sprintf(['%s\nLikely cause: viscosity step is unstable, nu*dt/width^2 = %.3g ' ...
                               '(needs <= 0.25 for the explicit step in getA).'], msg, d);
            end
        end
        warning('checkBlowUp:nonFinite', '%s', msg);
    end
end
