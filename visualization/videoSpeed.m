function varargout = videoSpeed(hist, opts)
%VIDEOSPEED  video of fluid speed in greyscale: black = still, white = fast
%   videoSpeed(hist)                    writes speed.mp4 to videoFolder()
%                                       (Downloads/fluid_videos) and opens it
%   videoSpeed(hist, Upsample=1)        blocky, one shade per cell
%   videoSpeed(hist, SpeedLimit=1e-3)   set what counts as "white" yourself [m/s]
%
%   the grey scale stays FIXED for the whole video; by default white is fitted
%   to a typical busy frame (ScaleQuantile=0.75, see runScale), and anything
%   faster stays white. Solid cells are drawn in blue.
%   frames are painted directly into pixels (see FrameCanvas), which is much
%   faster than capturing a MATLAB figure for every frame.
    arguments
        hist struct
        opts.FileName = "speed"             %plain name -> videoFolder()
        opts.FPS = 20
        opts.Frames = 1:numel(hist.t)
        opts.SpeedLimit = []         %[m/s] speed shown as pure white
        opts.ScaleQuantile = 0.75
        opts.Upsample = 8            %smooth samples per cell; 1 = one block per cell
        opts.Player {mustBeMember(opts.Player, ["system", "matlab", "none"])} = "system"
    end
    bad = checkBlowUp(hist, opts.Frames);             %frames with NaN/Inf: warn, keep out of the scale
    hist = screenLayout(hist);                        %(x, y) simulation order -> (y, x) screen order
    width = hist.width;
    solid = hist.solid;
    frames = opts.Frames;
    [ny, nx] = size(hist.P(:,:,1));
    lay = videoLayout(nx, ny);                         %figure fitted to the box's shape
    smooth = opts.Upsample > 1;

    %sample points: a fine grid (smooth, via getV) or cell centres (blocky)
    xs = linspace(0, nx, nx*max(opts.Upsample, 1) + 1);   %cell units
    ys = linspace(0, ny, ny*max(opts.Upsample, 1) + 1);
    [XS, YS] = meshgrid(xs, ys);
    inSolid = solid(sub2ind([ny nx], min(floor(YS)+1, ny), min(floor(XS)+1, nx)));
    [slip, solidSlip] = runConditions(hist);          %wall and solid conditions for getV
    speedAt = @(f) sampleSpeed(double(hist.U(:,:,:,f)), XS, YS, smooth, slip, solid.', solidSlip);

    %pass 1: fastest speed in each frame
    sPeak = zeros(size(frames));
    for n = 1:numel(frames)
        s = speedAt(frames(n));
        if smooth, sPeak(n) = max(s(~inSolid)); else, sPeak(n) = max(s(~solid)); end
    end
    sPeak(bad) = NaN;                                 %a blown-up frame would wreck the scale
    sLim = opts.SpeedLimit;
    if isempty(sLim), sLim = runScale(sPeak, opts.ScaleQuantile); end
    map = gray(256);

    %the figure is drawn once, as a template for every frame
    [fig, ax] = videoFigure(lay, nx, ny, width, map, [0 sLim], 'speed [m/s]');
    canvas = FrameCanvas(fig, ax, nx, ny, width);
    close(fig);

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
        canvas.paintMask(solid, [0.20 0.35 0.75]);    %solid cells in blue
        label = sprintf('t = %.3f s', hist.t(f));
        if sPeak(n) > 1.25*sLim, label = [label '   (fastest flow beyond white)']; end %#ok<AGROW>
        if bad(n), label = [label '   SIMULATION BLEW UP (NaN/Inf)']; end %#ok<AGROW>
        canvas.setTitle(label);
        writeVideo(writer, canvas.Frame);
    end
    clear cleanup                                     %closes the file
    fprintf('speed video: %s\n  white = %.3g m/s\n', file, sLim);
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
