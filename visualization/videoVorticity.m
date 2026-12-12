function varargout = videoVorticity(hist, opts)
%VIDEOVORTICITY  video of vorticity (spin): red = counter-clockwise, blue = clockwise
%   videoVorticity(hist)                     writes vorticity.mp4 to videoFolder() and opens it
%   videoVorticity(hist, Limit=50)           colour limit [1/s] yourself
%
%   vorticity w = dv/dx - du/dy, at the cell corners, straight from the face
%   velocities. This is the clearest picture of wakes: attached shear layers,
%   a fixed pair of vortices, or a vortex street. The colour scale is fixed for
%   the whole video: by default it saturates the strongest 1% of the fluid in a
%   typical frame (the shear layers right at the body are far stronger than the
%   wake, and would otherwise wash it out). Solid cells are grey.
    arguments
        hist struct
        opts.FileName = "vorticity"
        opts.FPS = 20
        opts.Frames = 1:numel(hist.t)
        opts.Limit = []              %[1/s] vorticity shown as full red / blue
        opts.Saturate = 0.02         %fraction of fluid corners allowed beyond the limit
        opts.Player {mustBeMember(opts.Player, ["system", "matlab", "none"])} = "system"
    end
    bad = checkBlowUp(hist, opts.Frames);
    hist = screenLayout(hist);                       %(y, x) screen order, row 1 at the bottom
    width = hist.width;
    solid = hist.solid;
    frames = opts.Frames;
    [ny, nx] = size(hist.P(:,:,1));
    lay = videoLayout(nx, ny);

    %corners that touch a solid cell or a wall are left out of the scale
    pad = true(ny+2, nx+2);  pad(2:end-1, 2:end-1) = solid;
    nearSolid = pad(1:end-1,1:end-1) | pad(2:end,1:end-1) | pad(1:end-1,2:end) | pad(2:end,2:end);
    fluid = ~nearSolid;

    lim = opts.Limit;
    if isempty(lim)
        pk = zeros(size(frames));
        for n = 1:numel(frames)
            w = abs(vort(hist.U(:,:,:,frames(n)), width));
            s = sort(w(fluid));
            pk(n) = s(max(1, ceil((1 - opts.Saturate)*numel(s))));
        end
        pk(bad) = NaN;
        lim = runScale(pk, 0.75);
    end
    map = blueWhiteRed(256);
    xs = 0:nx;  ys = 0:ny;                           %corners, cell units

    [fig, ax] = videoFigure(lay, nx, ny, width, map, [-lim lim], 'vorticity [1/s]  (red: counter-clockwise)');
    canvas = FrameCanvas(fig, ax, nx, ny, width);
    close(fig);

    [writer, file] = openVideo(opts.FileName, opts.FPS);
    cleanup = onCleanup(@() close(writer));
    for n = 1:numel(frames)
        f = frames(n);
        canvas.newFrame();
        canvas.paintSmooth(vort(hist.U(:,:,:,f), width), xs, ys, map, [-lim lim]);
        canvas.paintMask(solid, [0.45 0.45 0.45]);
        label = sprintf('t = %.3f s', hist.t(f));
        if bad(n), label = [label '   SIMULATION BLEW UP (NaN/Inf)']; end %#ok<AGROW>
        canvas.setTitle(label);
        writeVideo(writer, canvas.Frame);
    end
    clear cleanup
    fprintf('vorticity video: %s\n  full colour = %.3g 1/s\n', file, lim);
    playVideo(file, opts.Player);
    if nargout > 0, varargout{1} = file; end
end

function w = vort(U, width)
    %U in screen order (y, x): U(:,:,1) = u on left faces, U(:,:,2) = v on bottom faces
    %corner (r, c) sits at x = c-1, y = r-1 cells; edges are left at 0
    U = double(U);
    [nr, nc, ~] = size(U);                           %ny+1, nx+1
    w = zeros(nr, nc);
    u = U(:,:,1);  v = U(:,:,2);
    w(2:end-1, 2:end-1) = (v(2:end-1, 2:end-1) - v(2:end-1, 1:end-2) ...
                         - u(2:end-1, 2:end-1) + u(1:end-2, 2:end-1))/width;
end

function map = blueWhiteRed(n)
    t = linspace(-1, 1, n).';
    map = [min(1, 1 + t), 1 - abs(t), min(1, 1 - t)];
    map = 0.15 + 0.85*map;                           %soften the ends a little
    map(:, :) = min(map, 1);
end
