function hist = screenLayout(hist)
%SCREENLAYOUT  reorder a run's arrays from simulation order to screen order
%   the simulation stores arrays as (x, y): first index across, second index up,
%   e.g. U(i,j,1) is u on the left face of the cell i across and j up.
%   MATLAB images and meshgrid are (row, column) = (y, x), so the video code
%   works on transposed copies: U, P, INK and solid become (y, x), row 1 at the bottom.
%   getV still expects simulation order: pass it permute(U, [2 1 3]).
    hist.U = permute(hist.U, [2 1 3 4]);
    hist.P = permute(hist.P, [2 1 3]);
    hist.solid = hist.solid.';
    if isfield(hist, 'INK')
        hist.INK = permute(hist.INK, [2 1 3 4]);
    end
end
