function varargout = videoPressureQuiver(hist, opts)
%VIDEOPRESSUREQUIVER  video of pressure (blue = low, red = high) with velocity arrows
%   videoPressureQuiver(hist)                       writes pressure_quiver.mp4 to videoFolder()
%                                                   (Downloads/fluid_videos) and opens it
%   videoPressureQuiver(hist, Player="matlab")      open in MATLAB's player instead
%   videoPressureQuiver(hist, PressureLimit=1e-4)   set the colour scale yourself [Pa]
%
%   the colour scale and arrow scale stay FIXED for the whole video, so the
%   same colour / arrow length means the same value in every frame. By default
%   they're fitted to a typical busy frame (ScaleQuantile=0.75, see runScale);
%   frames more than 25% beyond it say so in the title.
%   pressure is shown relative to its mean (only differences matter in a closed box)
%   frames are painted directly into pixels (see FrameCanvas), which is much
%   faster than capturing a MATLAB figure for every frame.
    arguments
        hist struct
        opts.FileName = "pressure_quiver"   %plain name -> videoFolder()
        opts.FPS = 20
        opts.Frames = 1:numel(hist.t)
        opts.PressureLimit = []      %[Pa] colour scale is +-PressureLimit
        opts.SpeedLimit = []         %[m/s] speed drawn as one arrow-spacing long
        opts.ScaleQuantile = 0.75
        opts.MaxArrows = 25          %arrows across a square box; long boxes get more at the same spacing
        opts.Player {mustBeMember(opts.Player, ["system", "matlab", "none"])} = "system"
    end
    bad = checkBlowUp(hist, opts.Frames);             %frames with NaN/Inf: warn, keep out of the scales
    hist = screenLayout(hist);                        %(x, y) simulation order -> (y, x) screen order
    width = hist.width;
    solid = hist.solid;
    frames = opts.Frames;
    [ny, nx] = size(hist.P(:,:,1));
    xc = ((1:nx)-0.5)*width;
    yc = ((1:ny)-0.5)*width;

    %arrows: on dense grids, one arrow per step x step block of cells, showing
    %the block's AVERAGE velocity (so a jet one cell wide still shows up)
    lay = videoLayout(nx, ny, opts.MaxArrows);         %figure fitted to the box's shape
    step = lay.arrowStep;
    ri = ceil(step/2):step:ny;
    ci = ceil(step/2):step:nx;
    [Xa, Ya] = meshgrid(xc(ci), yc(ri));
    box = ones(step)/step^2;
    arrowsAt = @(f) blockVelocity(double(hist.U(:,:,:,f)), box, ri, ci);

    %pass 1: how big is the pressure and the arrow speed in each frame?
    pPeak = zeros(size(frames));
    sPeak = zeros(size(frames));
    for n = 1:numel(frames)
        p = relPressure(hist.P(:,:,frames(n)), solid);
        v = sort(abs(p(isfinite(p))));
        if isempty(v), pPeak(n) = NaN; else, pPeak(n) = v(ceil(0.98*numel(v))); end %ignore a stray spike cell or two
        [ua, va] = arrowsAt(frames(n));
        sPeak(n) = max(hypot(ua(:), va(:)));
    end
    pPeak(bad) = NaN;                                 %a blown-up frame would wreck the scales
    sPeak(bad) = NaN;
    pLim = opts.PressureLimit;
    if isempty(pLim), pLim = runScale(pPeak, opts.ScaleQuantile); end
    sLim = opts.SpeedLimit;
    if isempty(sLim), sLim = runScale(sPeak, opts.ScaleQuantile); end
    k = 0.9*step*width/sLim;                          %sLim -> arrow one spacing long

    map = blueWhiteRed(256);

    %the figure is drawn once, as a template for every frame
    [fig, ax] = videoFigure(lay, nx, ny, width, map, [-pLim pLim], 'p - mean(p) [Pa]');
    canvas = FrameCanvas(fig, ax, nx, ny, width);
    close(fig);
    arrowPx = 1.1*canvas.Scale;                       %arrow line width in pixels

    %pass 2: paint and write each frame
    [writer, file] = openVideo(opts.FileName, opts.FPS);
    cleanup = onCleanup(@() close(writer));
    for n = 1:numel(frames)
        f = frames(n);
        canvas.newFrame();
        canvas.paintCells(relPressure(hist.P(:,:,f), solid), map, [-pLim pLim]); %NaN (blown up) in magenta
        canvas.paintMask(solid, [0.45 0.45 0.45]);    %solids grey on top
        [ua, va] = arrowsAt(f);
        du = ua*k;
        dv = va*k;
        du(solid(ri, ci)) = NaN;                      %no arrows inside solids
        canvas.drawArrows(Xa, Ya, du, dv, [0 0 0], arrowPx);
        label = sprintf('t = %.3f s', hist.t(f));
        if pPeak(n) > 1.25*pLim, label = [label '   (pressure beyond colour scale)']; end %#ok<AGROW>
        if bad(n), label = [label '   SIMULATION BLEW UP (NaN/Inf)']; end %#ok<AGROW>
        canvas.setTitle(label);
        writeVideo(writer, canvas.Frame);
    end
    clear cleanup                                     %closes the file
    fprintf('pressure video: %s\n  colour scale +-%.3g Pa, arrow one spacing long = %.3g m/s\n', file, pLim, sLim);
    playVideo(file, opts.Player);
    if nargout > 0, varargout{1} = file; end   %file path, only if asked for
end

function [ua, va] = blockVelocity(U, box, ri, ci)
    %cell-centre velocity averaged over each arrow's block of cells
    [uc, vc] = cellVelocity(U);
    ua = conv2(uc, box, 'same');
    va = conv2(vc, box, 'same');
    ua = ua(ri, ci);
    va = va(ri, ci);
end

function p = relPressure(P, solid)
    p = double(P);
    ok = ~solid & isfinite(p);
    if any(ok(:)), p = p - mean(p(ok)); end          %mean of the fluid, NaN/Inf left out
    p(solid) = NaN;
end

function map = blueWhiteRed(n)
    %blue (low) -> white (mean pressure) -> red (high); black arrows stay readable
    anchors = [0.16 0.32 0.71;    %blue
               1.00 1.00 1.00;    %white
               0.75 0.13 0.15];   %red
    map = interp1([0 0.5 1], anchors, linspace(0, 1, n));
end
