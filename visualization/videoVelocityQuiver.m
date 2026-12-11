function varargout = videoVelocityQuiver(hist, opts)
%VIDEOVELOCITYQUIVER  video of fluid speed (smooth colour) with black direction arrows
%   the background COLOUR shows how fast the fluid moves (read the value off the
%   colour bar); it is sampled on a fine grid with getV, the same bilinear
%   interpolation the solver uses, so it looks continuous.
%   the black ARROWS show which way it moves.
%   videoVelocityQuiver(hist)                    writes velocity_quiver.mp4 to videoFolder()
%                                                (Downloads/fluid_videos) and opens it
%   videoVelocityQuiver(hist, ScaleArrows=true)  arrow length also grows with speed
%   videoVelocityQuiver(hist, SpeedLimit=0.01)   set the top of the colour bar yourself [m/s]
%   videoVelocityQuiver(hist, Upsample=1)        one flat colour per cell instead of smooth
%   videoVelocityQuiver(hist, Player="matlab")   open in MATLAB's player instead
%   videoVelocityQuiver(hist, Profile=true)      velocity PROFILES for a pipe/channel (below)
%
%   Profile=true: arrows in every cell the SHORT way across the box, at a few
%   stations spaced out the LONG way (the long direction is whichever of x/y is
%   longer). Each arrow starts on its station line and its length is
%   proportional to its speed, so the tips trace the profile (a parabola for
%   developed pipe flow); a thin line joins the tips. One scale for the whole
%   video: the fastest arrow of the run just reaches the next station.
%     Stations=5        how many profiles along the pipe
%     ProfileStep=1     cells between arrows across the pipe (1 = every cell)
%     ArrowLimit=0.02   speed of a full-length arrow [m/s] instead of the run's fastest
%     ProfileLines=false  no station lines or tip envelope, just arrows
%
%   the title shows the Reynolds number Re = U*D/nu of each frame:
%     U  mean speed of the incoming flow, across the pipe, halfway between the
%        inlet and the solid (mid-pipe if there is no solid)
%     D  the solid's size across the flow (the pipe's width if there is no solid)
%     nu from Nu=..., else hist.nu (add hist.nu=nu; in sim_main), else the
%        workspace variable nu; no Re is shown if none is found
%     ShowRe=false hides it; ReLength=0.007 sets D yourself [m]
%
%   the colour scale stays FIXED for the whole video, fitted to a typical busy
%   frame (ScaleQuantile=0.75, see runScale); faster flow takes the top colour,
%   and frames more than 25% beyond the scale say so in the title.
%   on dense grids each arrow shows the AVERAGE velocity of a block of cells,
%   spaced so MaxArrows would fit across a square box (a long tube gets
%   more arrows at the same spacing).
%   frames are painted directly into pixels (see FrameCanvas), which is much
%   faster than capturing a MATLAB figure for every frame.
    arguments
        hist struct
        opts.FileName = "velocity_quiver"  %plain name -> videoFolder()
        opts.FPS = 20
        opts.Frames = 1:numel(hist.t)
        opts.SpeedLimit = []         %[m/s] speed at the top of the colour bar
        opts.ScaleQuantile = 0.75
        opts.Upsample = 8            %smooth samples per cell; 1 = one flat colour per cell
        opts.ScaleArrows = false     %false: every arrow the same length (direction only)
        opts.MaxArrows = 25
        opts.Profile = false         %true: velocity profiles across a pipe (see above)
        opts.Stations = 5            %Profile: profiles along the pipe
        opts.ProfileStep = 1         %Profile: cells between arrows across the pipe
        opts.ArrowLimit = []         %Profile: [m/s] speed of a full-length arrow
        opts.ProfileLines = true     %Profile: station lines and the tip envelope
        opts.ShowRe = true           %Reynolds number in the title
        opts.Nu = []                 %[m^2/s] viscosity for Re (default: hist.nu or workspace nu)
        opts.ReLength = []           %[m] length D for Re (default: solid's size across the flow)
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
    smooth = opts.Upsample > 1;

    %background: speed on a fine grid (smooth, via getV) or per cell (blocky)
    xs = linspace(0, nx, nx*max(opts.Upsample, 1) + 1);   %cell units
    ys = linspace(0, ny, ny*max(opts.Upsample, 1) + 1);
    [XS, YS] = meshgrid(xs, ys);
    bgSolid = solid(sub2ind([ny nx], min(floor(YS)+1, ny), min(floor(XS)+1, nx)));
    [slip, solidSlip] = runConditions(hist);          %wall and solid conditions for getV
    speedAt = @(f) sampleSpeed(double(hist.U(:,:,:,f)), XS, YS, smooth, slip, solid.', solidSlip);

    lay = videoLayout(nx, ny, opts.MaxArrows);         %figure fitted to the box's shape
    if opts.Profile
        %arrows: every ProfileStep cells across the pipe, at Stations columns
        %(or rows) along it; each shows its own cell's velocity, not a block average
        alongX = nx >= ny;                            %the pipe runs along x
        if alongX, nLong = nx; nShort = ny; else, nLong = ny; nShort = nx; end
        gap = nLong/opts.Stations;                    %cells from one station to the next
        dir = flowDirection(double(hist.U(:,:,:,frames(end))), solid, alongX);
        seg0 = (0:opts.Stations-1)*gap;               %start of each station's stretch
        if dir > 0                                    %tails at the upstream end, so
            st = floor(seg0 + 0.1*gap) + 1;           %arrows point into their stretch
        else
            st = ceil(seg0 + 0.9*gap);
        end
        st = unique(min(max(st, 1), nLong));
        across = ceil(opts.ProfileStep/2):opts.ProfileStep:nShort;
        if alongX, ri = across; ci = st; else, ri = st; ci = across; end
        box = 1;
        L = 0.8*gap*width;                            %full arrow length [m]
        opts.ScaleArrows = true;                      %length = speed is the point
    else
        %arrows: one per step x step block of cells, showing the block's average velocity
        step = lay.arrowStep;
        ri = ceil(step/2):step:ny;
        ci = ceil(step/2):step:nx;
        box = ones(step)/step^2;
        L = 0.8*step*width;                           %full arrow length [m]
    end
    [Xa, Ya] = meshgrid(xc(ci), yc(ri));              %arrow centres (Profile: tails)
    arrowsAt = @(f) blockVelocity(double(hist.U(:,:,:,f)), box, ri, ci);
    arrowSolid = solid(ri, ci);                       %arrows sitting in a solid cell

    %pass 1: fastest flow in each frame -> one fixed colour scale
    sPeak = zeros(size(frames));                      %background
    aPeak = zeros(size(frames));                      %arrows (only used with ScaleArrows)
    for n = 1:numel(frames)
        s = speedAt(frames(n));
        if smooth, sPeak(n) = max(s(~bgSolid)); else, sPeak(n) = max(s(~solid)); end
        [ua, va] = arrowsAt(frames(n));
        aPeak(n) = max(hypot(ua(:), va(:)));
    end
    sPeak(bad) = NaN;                                 %a blown-up frame would wreck the scale
    aPeak(bad) = NaN;

    %Reynolds number of each frame, Re = U*D/nu
    re = reynoldsSetup(hist, solid, width, frames, opts);
    Re = NaN(size(frames));
    if re.show
        for n = 1:numel(frames)
            Re(n) = re.U(double(hist.U(:,:,:,frames(n))))*re.D/re.nu;
        end
    end
    sLim = opts.SpeedLimit;
    if isempty(sLim), sLim = runScale(sPeak, opts.ScaleQuantile); end
    if opts.Profile
        aLim = opts.ArrowLimit;                       %fastest arrow of the run = full length,
        if isempty(aLim), aLim = max([aPeak(isfinite(aPeak)) eps]); end %so profiles never run into the next
    else
        aLim = runScale(aPeak, opts.ScaleQuantile);
    end

    %colours: the middle 80% of turbo (bright blue -> green -> yellow -> orange-red),
    %leaving out its very dark ends so black arrows stay visible everywhere
    full = turbo(320);
    map = full(33:288, :);

    %the figure is drawn once, as a template for every frame
    [fig, ax] = videoFigure(lay, nx, ny, width, map, [0 sLim], 'speed [m/s]');
    canvas = FrameCanvas(fig, ax, nx, ny, width);
    close(fig);
    arrowPx = 1.2*canvas.Scale;                       %arrow line width in pixels
    headMax = Inf;
    if opts.Profile                                   %heads no wider than the gap between arrows
        headMax = 0.9*opts.ProfileStep*width*canvas.PxPerM;
    end

    %pass 2: paint and write each frame
    [writer, file] = openVideo(opts.FileName, opts.FPS);
    cleanup = onCleanup(@() close(writer));
    for n = 1:numel(frames)
        f = frames(n);
        canvas.newFrame();
        if smooth
            canvas.paintSmooth(speedAt(f), xs, ys, map, [0 sLim]);
        else
            canvas.paintCells(speedAt(f), map, [0 sLim]);
        end
        canvas.paintMask(solid, [0.55 0.55 0.55]);
        [ua, va] = arrowsAt(f);
        speed = hypot(ua, va);
        if opts.ScaleArrows
            du = ua*L/aLim;                           %aLim -> full length
            dv = va*L/aLim;
        else
            du = L*ua./speed;                         %unit direction x full length
            dv = L*va./speed;
        end
        hide = speed == 0 | ~isfinite(speed) | arrowSolid; %no arrow in still fluid, solid or blown-up cells
        if opts.Profile && opts.ProfileLines
            drawProfileLines(canvas, Xa, Ya, du, dv, arrowSolid, alongX, nShort*width, ...
                             ~slip, canvas.Scale);
        end
        du(hide) = NaN;
        dv(hide) = NaN;
        if opts.Profile                               %tail on the station: centre half an arrow on
            canvas.drawArrows(Xa + du/2, Ya + dv/2, du, dv, [0 0 0], arrowPx, 0, [], headMax);
        else
            canvas.drawArrows(Xa, Ya, du, dv, [0 0 0], arrowPx);
        end
        label = sprintf('t = %.3f s', hist.t(f));
        if isfinite(Re(n)), label = [label '   Re = ' reText(Re(n))]; end %#ok<AGROW>
        if sPeak(n) > 1.25*sLim, label = [label '   (fastest flow beyond colour scale)']; end %#ok<AGROW>
        if bad(n), label = [label '   SIMULATION BLEW UP (NaN/Inf)']; end %#ok<AGROW>
        canvas.setTitle(label);
        writeVideo(writer, canvas.Frame);
    end
    clear cleanup                                     %closes the file
    fprintf('velocity video: %s\n  top of colour bar = %.3g m/s\n', file, sLim);
    if opts.Profile
        fprintf('  full-length arrow (%.3g m) = %.3g m/s\n', L, aLim);
    end
    if re.show
        fprintf('  Re = U*D/nu with D = %.3g m (%s), nu = %.3g m^2/s,\n     U = mean incoming speed at %s; last frame Re = %s\n', ...
                re.D, re.Dwhat, re.nu, re.where, reText(Re(find(isfinite(Re), 1, 'last'))));
    elseif opts.ShowRe
        fprintf('  no Re shown: viscosity unknown (add hist.nu=nu; in sim_main, or pass Nu=...)\n');
    end
    playVideo(file, opts.Player);
    if nargout > 0, varargout{1} = file; end          %file path, only if asked for
end

function s = sampleSpeed(U, XS, YS, smooth, slip, solid, solidSlip)
    %solid in (x, y) simulation order, like getV
    if smooth
        V = getV(permute(U, [2 1 3]), XS, YS, slip, solid, solidSlip);   %getV wants (x, y) order
        s = hypot(V(:,:,1), V(:,:,2));
    else
        [uc, vc] = cellVelocity(U);
        s = hypot(uc, vc);
    end
end

function [ua, va] = blockVelocity(U, box, ri, ci)
    %cell-centre velocity averaged over each arrow's block of cells
    [uc, vc] = cellVelocity(U);
    ua = conv2(uc, box, 'same');
    va = conv2(vc, box, 'same');
    ua = ua(ri, ci);
    va = va(ri, ci);
end

function dir = flowDirection(U, solid, alongX)
    %+1 if the fluid mostly moves the +long way (right or up), -1 if the other way
    [uc, vc] = cellVelocity(U);
    if alongX, w = uc; else, w = vc; end
    w = w(~solid);
    dir = sign(sum(w(isfinite(w))));                  %NaN/Inf cells (blown-up run) left out
    if dir == 0, dir = 1; end
end

function drawProfileLines(canvas, Xa, Ya, du, dv, arrowSolid, alongX, span, noSlip, scale)
    %thin grey line along each station, and a black line through the arrow tips;
    %with no-slip walls the envelope closes on the station at each wall (u = 0 there)
    if ~alongX                                        %stations are rows: make them columns
        Xa = Xa.';  Ya = Ya.';  du = du.';  dv = dv.';  arrowSolid = arrowSolid.';
    end
    for k = 1:size(Xa, 2)
        if alongX
            canvas.drawLine(Xa(1,k)*[1 1], [0 span], [0.25 0.25 0.25], 0.6*scale);
        else
            canvas.drawLine([0 span], Ya(1,k)*[1 1], [0.25 0.25 0.25], 0.6*scale);
        end
        tx = Xa(:,k) + du(:,k);
        ty = Ya(:,k) + dv(:,k);
        tx(arrowSolid(:,k)) = NaN;                    %break the envelope at solids
        ty(arrowSolid(:,k)) = NaN;
        if noSlip                                     %zero velocity on both walls
            if alongX
                tx = [Xa(1,k); tx; Xa(1,k)];  ty = [0; ty; span];
            else
                tx = [0; tx; span];  ty = [Ya(1,k); ty; Ya(1,k)];
            end
        end
        canvas.drawLine(tx, ty, [0 0 0], 0.9*scale);
    end
end

function re = reynoldsSetup(hist, solid, width, frames, opts)
    %how to measure Re = U*D/nu for this run (screen order: solid is ny x nx)
    re.show = false;
    re.nu = opts.Nu;
    if isempty(re.nu) && isfield(hist, 'nu'), re.nu = hist.nu; end
    if isempty(re.nu)
        try, re.nu = evalin('base', 'nu'); catch, end %#ok<CTCH> sim_main's workspace
    end
    if ~opts.ShowRe || isempty(re.nu) || ~isscalar(re.nu) || ~(re.nu > 0), return; end
    [ny, nx] = size(solid);
    alongX = nx >= ny;                                %the pipe runs along its longer side
    S = solid;
    if ~alongX, S = S.'; end                          %rows = across the pipe, columns = along it
    nL = size(S, 2);
    dir = flowDirection(double(hist.U(:,:,:,frames(end))), solid, alongX);
    cols = find(any(S, 1));                           %stretch of the pipe the solid sits in
    if isempty(cols)
        re.D = size(S, 1)*width;  re.Dwhat = 'pipe width';
        probe = ceil(nL/2);
    else
        re.D = max(sum(S(:, cols), 1))*width;  re.Dwhat = 'solid''s size across the flow';
        if dir > 0, probe = max(1, floor(cols(1)/2));            %halfway inlet -> solid
        else,       probe = min(nL, ceil((cols(end) + nL + 1)/2)); end
    end
    if ~isempty(opts.ReLength), re.D = opts.ReLength; re.Dwhat = 'given'; end
    fluid = ~S(:, probe);
    if alongX
        re.where = sprintf('x = %.3g m', (probe - 0.5)*width);
        re.U = @(U) incoming(U, probe, fluid, true);
    else
        re.where = sprintf('y = %.3g m', (probe - 0.5)*width);
        re.U = @(U) incoming(U, probe, fluid, false);
    end
    re.show = true;
end

function u = incoming(U, probe, fluid, alongX)
    %mean along-pipe speed over the fluid cells of one line across the pipe
    [uc, vc] = cellVelocity(U);
    if alongX, w = uc(:, probe); else, w = vc(probe, :).'; end
    u = abs(mean(w(fluid)));
end

function str = reText(Re)
    %Re as a short label: whole numbers from 100 up, 3 significant figures below
    if isempty(Re) || ~isfinite(Re), str = '-'; return; end
    if Re >= 100, str = sprintf('%.0f', Re); else, str = sprintf('%.3g', Re); end
end
