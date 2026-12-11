function plotVelocityDiscrete(U, width, opts)
%PLOTVELOCITYDISCRETE  the velocity field exactly as the grid stores it
%   one flat colour block (speed) and one arrow per cell
%   plotVelocityDiscrete(U, width)
%   plotVelocityDiscrete(U, width, Solid=solid, CLim=[0 vmax], Title="...", Axes=ax)
%   arrows are drawn to a fixed scale: an arrow one cell long = CLim(2)
%   U is nx+1 x ny+1 x 2 and solid nx x ny, (x, y) order like the simulation
    arguments
        U
        width
        opts.Solid = []
        opts.Axes = []
        opts.CLim = []
        opts.Title = "velocity (discrete)"
    end
    ax = opts.Axes;
    if isempty(ax), ax = gca; end
    U = permute(U, [2 1 3]);       %(x, y) simulation order -> (y, x) image order
    opts.Solid = opts.Solid.';

    [uc, vc] = cellVelocity(U);
    [ny, nx] = size(uc);
    xc = ((1:nx)-0.5)*width;     %cell centres [m]
    yc = ((1:ny)-0.5)*width;
    speed = hypot(uc, vc);
    cl = opts.CLim;
    if isempty(cl), cl = [0, max(max(speed(:)), eps)]; end

    cla(ax);
    hold(ax, 'on');
    imagesc(ax, xc, yc, speed);                  %one flat block per cell
    [Xc, Yc] = meshgrid(xc, yc);
    s = 0.9*width/cl(2);                         %fastest arrow ~ one cell long
    quiver(ax, Xc, Yc, uc*s, vc*s, 0, 'k', 'Alignment', 'center');
    formatFieldAxes(ax, width, nx, ny, cl, opts.Title, 'speed [m/s]', opts.Solid);
end
