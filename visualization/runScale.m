function s = runScale(peaks, q)
%RUNSCALE  one fixed colour/arrow scale for a whole video
%   s = runScale(peaks, q)
%   peaks : the size of the field in each frame (one number per frame)
%   q     : which frame to fit, as a fraction of frames (0..1)
%           q = 1    -> fit the single strongest frame (nothing ever saturates,
%                       but quiet frames can look blank)
%           q = 0.75 -> fit a typical busy frame: about 3/4 of frames stay
%                       within the scale, the strongest 1/4 saturate
%   frames that are exactly zero (e.g. the starting state), NaN or Inf (a run
%   that blew up, see checkBlowUp) are ignored
    peaks = sort(peaks(isfinite(peaks) & peaks > 0));
    if isempty(peaks)
        s = 1;      %nothing happens in the run; any scale works
        return
    end
    s = peaks(max(1, ceil(q*numel(peaks))));
end
