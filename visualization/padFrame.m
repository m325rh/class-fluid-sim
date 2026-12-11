function F = padFrame(F, rgb)
%PADFRAME  add a plain border so the frame is a multiple of 16 px each way
%   F = padFrame(F)          white border
%   F = padFrame(F, rgb)     border colour, 0..1
%   MATLAB's MP4 encoder on macOS corrupts frames whose size is not a multiple
%   of 16: rows come out shifted, so the picture shears into diagonal streaks
%   and the colour bar wraps off the sides. Padding avoids that; the border is
%   split evenly on both sides so the picture stays centred.
    if nargin < 2, rgb = [1 1 1]; end
    [h, w, ~] = size(F);
    ph = mod(-h, 16);
    pw = mod(-w, 16);
    if ph == 0 && pw == 0, return; end
    bg = uint8(round(255*rgb));
    P = repmat(reshape(bg, 1, 1, 3), h + ph, w + pw);
    top = floor(ph/2);
    left = floor(pw/2);
    P(top + (1:h), left + (1:w), :) = F;
    F = P;
end
