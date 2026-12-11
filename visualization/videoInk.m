function varargout = videoInk(hist, opts)
%VIDEOINK  video of the ink colours, with velocity arrows coloured by speed
%   the BACKGROUND is the ink: channel 1 red, 2 green, 3 blue, mixed like light
%   (red + green = yellow, all three = white, no ink = black). Between grid
%   points the ink is bilinearly interpolated, so it looks continuous.
%   the ARROWS show which way the fluid moves; their COLOUR is the speed (read it
%   off the colour bar).
%   needs hist.INK (ink at every saved frame, see the Run section of sim_main).
%
%   videoInk(hist)                      writes ink.mp4 to videoFolder()
%                                       (Downloads/fluid_videos) and opens it
%   videoInk(hist, Normalize="frame")   rescale each colour on its own (faint colours stay
%                                       visible, but the mix no longer matches your RGB)
%   videoInk(hist, Normalize="run")     one fixed brightness scale per colour for the
%                                       whole video, instead of rescaling every frame
%   videoInk(hist, Gamma=0.5)           brighten faint ink (1 = brightness ~ amount)
%   videoInk(hist, Background="white")  ink as dye on white water instead of light on black
%   videoInk(hist, ScaleArrows=true)    arrow length also grows with speed
%   videoInk(hist, Arrows=false)        ink only
%
%   NORMALIZING: ink thins out as it spreads, so amounts are divided by a scale:
%     Normalize="shared" (default) ONE scale for all colours = the largest amount of
%                                  any colour in this frame. The ratio between the
%                                  colours is kept, so INK amounts 230:230:250 show
%                                  as RGB 230,230,250 at the brightest point
%     Normalize="frame"            scale = each colour's own largest amount in this
%                                  frame, so every colour stays visible all video
%                                  (use when amounts differ hugely, e.g. 1e3 vs 1e6)
%     Normalize="run"              scale fixed for the whole video (fitted like the
%                                  other videos, ScaleQuantile), so you can watch
%                                  ink fade as it spreads
%   brightness = (amount/scale)^Gamma, clipped to 0..1. Negative ink shows as none.
%
%   INK layout: (nx+1) x (ny+1) x colours is read as values on the cell CORNERS
%   (x = 0..nx, y = 0..ny); nx x ny x colours as values at cell CENTRES.
    arguments
        hist struct
        opts.FileName = "ink"                   %plain name -> videoFolder()
        opts.FPS = 20
        opts.Frames = 1:numel(hist.t)
        opts.Normalize {mustBeMember(opts.Normalize, ["shared", "frame", "run"])} = "shared"
        opts.Gamma = 1
        opts.InkColors = [1 0 0; 0 1 0; 0 0 1]  %colour of each ink channel, one row each
        opts.Background {mustBeMember(opts.Background, ["black", "white"])} = "black"
        opts.Arrows = true
        opts.SpeedLimit = []                    %[m/s] speed at the top of the colour bar
        opts.ScaleQuantile = 0.75
        opts.ScaleArrows = false                %false: every arrow the same length
        opts.MaxArrows = 15                     %arrows across a square box (fewer = more ink visible)
        opts.Player {mustBeMember(opts.Player, ["system", "matlab", "none"])} = "system"
    end
    if ~isfield(hist, 'INK')
        error('videoInk:noInk', ['hist has no INK field. In the Run section of sim_main, ' ...
              'save it next to hist.U and hist.P:\n' ...
              '  hist.INK=zeros([size(INK) nFrames], ''single''); hist.INK(:,:,:,1)=INK;\n' ...
              '  and inside "if mod(step, saveEvery)==0":  hist.INK(:,:,:,frame)=INK;']);
    end
    bad = checkBlowUp(hist, opts.Frames);             %frames with NaN/Inf: warn, keep out of the scales
    hist = screenLayout(hist);                        %(x, y) simulation order -> (y, x) screen order
    width = hist.width;
    solid = hist.solid;
    frames = opts.Frames;
    [ny, nx] = size(hist.P(:,:,1));
    xc = ((1:nx)-0.5)*width;
    yc = ((1:ny)-0.5)*width;

    %where the ink values sit, in cell units
    [ir, ic, nc] = size(hist.INK(:,:,:,1));
    if ir == ny+1 && ic == nx+1
        xs = 0:nx;          ys = 0:ny;          %cell corners
    elseif ir == ny && ic == nx
        xs = (1:nx) - 0.5;  ys = (1:ny) - 0.5;  %cell centres
    else
        error('videoInk:size', 'hist.INK is %d x %d per colour; expected %d x %d (corners) or %d x %d (centres).', ...
              ic, ir, nx+1, ny+1, nx, ny);
    end
    colours = opts.InkColors;
    if nc > size(colours, 1)
        error('videoInk:colours', 'INK has %d channels but InkColors has only %d rows.', nc, size(colours, 1));
    end
    colours = colours(1:nc, :);
    if nc == 1 && isequal(opts.InkColors, [1 0 0; 0 1 0; 0 0 1]), colours = [1 1 1]; end %single ink: white

    %arrows: one per step x step block of cells, showing the block's average velocity
    lay = videoLayout(nx, ny, opts.MaxArrows);         %figure fitted to the box's shape
    step = lay.arrowStep;
    ri = ceil(step/2):step:ny;
    ci = ceil(step/2):step:nx;
    [Xa, Ya] = meshgrid(xc(ci), yc(ri));
    box = ones(step)/step^2;
    arrowsAt = @(f) blockVelocity(double(hist.U(:,:,:,f)), box, ri, ci);
    arrowSolid = solid(ri, ci);
    L = 0.8*step*width;                                 %full arrow length [m]

    %pass 1: ink and speed peaks in each frame -> fixed scales
    inkPeak = zeros(nc, numel(frames));
    sPeak = zeros(1, numel(frames));
    for n = 1:numel(frames)
        inkPeak(:, n) = reshape(max(max(hist.INK(:,:,:,frames(n)), [], 1), [], 2), nc, 1);
        [ua, va] = arrowsAt(frames(n));
        sPeak(n) = max(hypot(ua(:), va(:)));
    end
    inkPeak(:, bad) = NaN;                            %a blown-up frame would wreck the scales
    sPeak(bad) = NaN;
    inkScale = zeros(nc, 1);
    for k = 1:nc, inkScale(k) = runScale(inkPeak(k, :), opts.ScaleQuantile); end
    sLim = opts.SpeedLimit;
    if isempty(sLim), sLim = runScale(sPeak, opts.ScaleQuantile); end

    %arrow colours: the middle 80% of turbo (blue -> green -> yellow -> red)
    full = turbo(320);
    map = full(33:288, :);

    %the figure is drawn once, as a template for every frame
    if opts.Arrows, cbMap = map; else, cbMap = []; end
    [fig, ax] = videoFigure(lay, nx, ny, width, cbMap, [0 sLim], 'arrow colour: speed [m/s]');
    canvas = FrameCanvas(fig, ax, nx, ny, width);
    close(fig);
    corePx = 1.3*canvas.Scale;                          %coloured arrow line width [px]
    edgePx = 0.6*canvas.Scale;                          %dark outline each side, readable on bright ink
    hR = numel(canvas.Rows);
    hC = numel(canvas.Cols);

    %pass 2: paint and write each frame
    [writer, file] = openVideo(opts.FileName, opts.FPS);
    cleanup = onCleanup(@() close(writer));
    for n = 1:numel(frames)
        f = frames(n);
        canvas.newFrame();

        %ink -> colour
        if opts.Background == "black"
            img = zeros(hR, hC, 3);
        else
            img = ones(hR, hC, 3);
        end
        for k = 1:nc
            if opts.Normalize == "shared"
                s = max(inkPeak(:, n));                 %same scale for every colour
            elseif opts.Normalize == "frame"
                s = inkPeak(k, n);
            else
                s = inkScale(k);
            end
            if s <= 0, continue; end                    %no ink of this colour
            a = canvas.interpolate(double(hist.INK(:,:,k,f))/s, xs, ys);
            a = min(max(a, 0), 1).^opts.Gamma;           %brightness 0..1
            if opts.Background == "black"
                img = img + a.*reshape(colours(k, :), 1, 1, 3);           %light adds up
            else
                img = img.*(1 - a.*reshape(1 - colours(k, :), 1, 1, 3));   %dye filters
            end
        end
        canvas.paintImage(img);
        canvas.paintMask(solid, [0.55 0.55 0.55]);

        %arrows: direction (and length if ScaleArrows), coloured by speed
        if opts.Arrows
            [ua, va] = arrowsAt(f);
            speed = hypot(ua, va);
            if opts.ScaleArrows
                du = ua*L/sLim;
                dv = va*L/sLim;
            else
                du = L*ua./speed;
                dv = L*va./speed;
            end
            hide = speed <= 1e-3*sLim | arrowSolid;    %no arrow in (almost) still fluid
            du(hide) = NaN;
            dv(hide) = NaN;
            ci_ = min(max(round(speed(:)/sLim*(size(map, 1) - 1)) + 1, 1), size(map, 1));
            canvas.drawArrows(Xa, Ya, du, dv, map(ci_, :), corePx, edgePx); %dark outline
        end

        label = sprintf('t = %.3f s', hist.t(f));
        if opts.Arrows && sPeak(n) > 1.25*sLim, label = [label '   (fastest flow beyond colour scale)']; end %#ok<AGROW>
        if bad(n), label = [label '   SIMULATION BLEW UP (NaN/Inf)']; end %#ok<AGROW>
        canvas.setTitle(label);
        writeVideo(writer, canvas.Frame);
    end
    clear cleanup                                       %closes the file
    fprintf('ink video: %s\n', file);
    if opts.Normalize == "run"
        fprintf('  full brightness = %s (ink amount per colour)\n', mat2str(inkScale', 3));
    elseif opts.Normalize == "shared"
        fprintf('  all colours share one scale (the brightest ink in each frame)\n');
    else
        fprintf('  each colour rescaled to its own peak every frame\n');
    end
    if opts.Arrows, fprintf('  top of colour bar = %.3g m/s\n', sLim); end
    playVideo(file, opts.Player);
    if nargout > 0, varargout{1} = file; end            %file path, only if asked for
end

function [ua, va] = blockVelocity(U, box, ri, ci)
    %cell-centre velocity averaged over each arrow's block of cells
    [uc, vc] = cellVelocity(U);
    ua = conv2(uc, box, 'same');
    va = conv2(vc, box, 'same');
    ua = ua(ri, ci);
    va = va(ri, ci);
end
