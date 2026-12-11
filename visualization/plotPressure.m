function plotPressure(P, width, opts)
%PLOTPRESSURE  cell-centred pressure, shown relative to its mean
%   (only pressure differences matter in a closed box: the solver fixes P
%   only up to a constant)
%   plotPressure(P, width)
%   plotPressure(P, width, Solid=solid, CLim=[-pmax pmax], Title="...", Axes=ax)
%   P and solid are nx x ny, (x, y) order like the simulation
    arguments
        P
        width
        opts.Solid = []
        opts.Axes = []
        opts.CLim = []
        opts.Title = "pressure"
    end
    ax = opts.Axes;
    if isempty(ax), ax = gca; end
    P = P.';                       %(x, y) simulation order -> (y, x) image order
    opts.Solid = opts.Solid.';

    [ny, nx] = size(P);
    solid = opts.Solid;
    if isempty(solid), solid = false(ny, nx); end
    P = P - mean(P(~solid));
    P(solid) = NaN;
    cl = opts.CLim;
    if isempty(cl)
        m = max(abs(P(:)), [], 'omitnan');
        cl = [-1 1]*max(m, eps);
    end

    cla(ax);
    imagesc(ax, ((1:nx)-0.5)*width, ((1:ny)-0.5)*width, P, 'AlphaData', ~isnan(P));
    formatFieldAxes(ax, width, nx, ny, cl, opts.Title, 'p - mean(p) [Pa]', opts.Solid);
end
