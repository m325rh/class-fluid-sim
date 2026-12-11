function plotVelocitySmooth(U, width, opts)
%PLOTVELOCITYSMOOTH  the velocity field drawn as if it were continuous
%   speed is sampled on a fine grid with getV (the same bilinear
%   interpolation the solver uses), with streamlines on top
%   plotVelocitySmooth(U, width)
%   plotVelocitySmooth(U, width, Solid=solid, CLim=[0 vmax], Upsample=8, Streamlines=true, Slip=true, SolidSlip=true)
    arguments
        U
        width
        opts.Solid = []
        opts.Axes = []
        opts.CLim = []
        opts.Title = "velocity (smoothed)"
        opts.Upsample = 8          %fine samples per cell in each direction
        opts.Streamlines = true
        opts.Slip = true           %wall condition passed to getV
        opts.SolidSlip = true      %solid condition passed to getV
    end
    ax = opts.Axes;
    if isempty(ax), ax = gca; end

    [nx1, ny1, ~] = size(U);      %U is (x, y) order like the simulation
    nx = nx1-1;
    ny = ny1-1;
    solid = opts.Solid;            %(x, y) order, for getV
    if isempty(solid), solid = false(nx, ny); end
    opts.Solid = opts.Solid.';     %(x, y) -> (y, x) image order for formatFieldAxes
    xf = linspace(0, nx, nx*opts.Upsample+1);   %cell units
    yf = linspace(0, ny, ny*opts.Upsample+1);
    [XF, YF] = meshgrid(xf, yf);
    V = getV(U, XF, YF, opts.Slip, solid, opts.SolidSlip);
    speed = hypot(V(:,:,1), V(:,:,2));
    cl = opts.CLim;
    if isempty(cl), cl = [0, max(max(speed(:)), eps)]; end

    cla(ax);
    hold(ax, 'on');
    imagesc(ax, xf*width, yf*width, speed);
    if opts.Streamlines && max(speed(:)) > 1e-12
        h = streamslice(ax, XF*width, YF*width, V(:,:,1), V(:,:,2));
        set(h, 'Color', 'w', 'LineWidth', 0.8);
    end
    formatFieldAxes(ax, width, nx, ny, cl, opts.Title, 'speed [m/s]', opts.Solid);
end
