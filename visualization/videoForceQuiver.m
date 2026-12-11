
function varargout = videoForceQuiver(hist, opts)
%VIDEOFORCEQUIVER Video of fluid forces on solids over a speed background.
%
% Both pressure and shear forces are cell-centered:
%   F_pressure: (nx, ny, 2)
%   F_shear:    (nx, ny, 2)
%
% Both use (x,y) component ordering.
%
% videoForceQuiver(hist)
% videoForceQuiver(hist, ForceType="pressure")
% videoForceQuiver(hist, ForceType="shear")
% videoForceQuiver(hist, ForceType="total")

    arguments
        hist struct
        opts.FileName = "force_quiver"
        opts.FPS = 20
        opts.Frames = 1:numel(hist.t)
        opts.ForceType {mustBeMember(opts.ForceType, ["total", "pressure", "shear"])} = "total"
        opts.ArrowLimit = []
        opts.ArrowLength = 3
        opts.ShowNet = true
        opts.NetLimit = []
        opts.NetLength = 8
        opts.SpeedLimit = []
        opts.ScaleQuantile = 0.75
        opts.Upsample = 8
        opts.Player {mustBeMember(opts.Player, ["system", "matlab", "none"])} = "system"
    end

    if ~isfield(hist, 'F_pressure') || ~isfield(hist, 'F_shear')
        error('videoForceQuiver:noForces', ...
            'hist needs F_pressure and F_shear.');
    end

    bad = checkBlowUp(hist, opts.Frames);

    forceAt = @(f) forceFrame(hist, f, opts.ForceType);

    hist = screenLayout(hist);

    width = hist.width;
    solid = hist.solid;
    frames = opts.Frames;

    [ny, nx] = size(hist.P(:,:,1));

    smooth = opts.Upsample > 1;

    % Background grid
    xs = linspace(0, nx, nx*max(opts.Upsample,1)+1);
    ys = linspace(0, ny, ny*max(opts.Upsample,1)+1);

    [XS, YS] = meshgrid(xs, ys);

    bgSolid = solid(sub2ind([ny nx], ...
        min(floor(YS)+1,ny), min(floor(XS)+1,nx)));

    [slip, solidSlip] = runConditions(hist);

    speedAt = @(f) sampleSpeed(double(hist.U(:,:,:,f)), ...
        XS, YS, smooth, slip, solid.', solidSlip);

    % All forces are cell-centered
    [Xc,Yc] = ndgrid( ...
        ((1:nx)-0.5)*width, ...
        ((1:ny)-0.5)*width);

    % Net force arrow location
    [sr,sc] = find(solid);

    centre = [mean(sc)-0.5, mean(sr)-0.5]*width;

    % Pass 1: calculate scales and net forces
    fPeak = zeros(size(frames));
    nPeak = zeros(size(frames));
    sPeak = zeros(size(frames));
    net = zeros(numel(frames),2);

    for n = 1:numel(frames)

        [Fp,Fs] = forceAt(frames(n));

        % Net force
        F = Fp + Fs;

        net(n,:) = [ ...
            sum(F(:,:,1),'all'), ...
            sum(F(:,:,2),'all') ...
        ];

        % Largest individual force vector
        fPeak(n) = max(hypot(F(:,:,1),F(:,:,2)),[],'all');

        nPeak(n) = hypot(net(n,1),net(n,2));

        % Background speed
        s = speedAt(frames(n));

        if smooth
            sPeak(n) = max(s(~bgSolid));
        else
            sPeak(n) = max(s(~solid));
        end
    end

    fPeak(bad) = NaN;
    nPeak(bad) = NaN;
    sPeak(bad) = NaN;

    fLim = opts.ArrowLimit;
    if isempty(fLim)
        fLim = runScale(fPeak,opts.ScaleQuantile);
    end

    nLim = opts.NetLimit;
    if isempty(nLim)
        nLim = runScale(nPeak,opts.ScaleQuantile);
    end

    sLim = opts.SpeedLimit;
    if isempty(sLim)
        sLim = runScale(sPeak,opts.ScaleQuantile);
    end

    kFace = opts.ArrowLength*width/fLim;
    kNet = opts.NetLength*width/nLim;

    % Colour map
    full = turbo(320);
    map = full(33:288,:);

    % Figure
    lay = videoLayout(nx,ny);

    [fig,ax] = videoFigure(lay,nx,ny,width,map,[0 sLim], ...
        'speed [m/s]');

    canvas = FrameCanvas(fig,ax,nx,ny,width);

    close(fig);

    facePx = 1.2*canvas.Scale;
    netPx = 3*canvas.Scale;

    % Pass 2: render video
    [writer,file] = openVideo(opts.FileName,opts.FPS);

    cleanup = onCleanup(@() close(writer));

    for n = 1:numel(frames)

        f = frames(n);

        canvas.newFrame();

        % Background
        if smooth
            canvas.paintSmooth(speedAt(f),xs,ys,map,[0 sLim]);
        else
            canvas.paintCells(speedAt(f),map,[0 sLim]);
        end

        canvas.paintMask(solid,[0.55 0.55 0.55]);

        % Forces
        [Fp,Fs] = forceAt(f);

        F = Fp + Fs;

        du = F(:,:,1)*kFace;
        dv = F(:,:,2)*kFace;

        % Suppress zero-force arrows
        none = du == 0 & dv == 0;
        du(none) = NaN;
        dv(none) = NaN;

        % All force arrows originate at cell centers
        canvas.drawArrows( ...
            Xc(:)+du(:)/2, ...
            Yc(:)+dv(:)/2, ...
            du(:),dv(:), ...
            [0 0 0],facePx);

        % Net force
        if opts.ShowNet && ~isempty(sr) && nPeak(n) > 0

            d = net(n,:)*kNet;

            canvas.drawArrows( ...
                centre(1)+d(1)/2, ...
                centre(2)+d(2)/2, ...
                d(1),d(2), ...
                [1 1 1],netPx,canvas.Scale);
        end

        % Title
        label = sprintf( ...
            't = %.3f s   drag = %.3g   lift = %.3g', ...
            hist.t(f),net(n,1),net(n,2));

        if fPeak(n) > 1.25*fLim
            label = [label '   (forces beyond arrow scale)'];
        end

        if bad(n)
            label = [label '   SIMULATION BLEW UP (NaN/Inf)'];
        end

        canvas.setTitle(label);

        writeVideo(writer,canvas.Frame);
    end

    clear cleanup

    fprintf(['force video (%s): %s\n  top of colour bar = %.3g m/s\n' ...
        '  cell arrow %g cells long = %.3g, net arrow %g cells long = %.3g [N/m]\n'], ...
        opts.ForceType,file,sLim,opts.ArrowLength,fLim, ...
        opts.NetLength,nLim);

    playVideo(file,opts.Player);

    if nargout > 0
        varargout{1} = file;
    end
end


function [Fp,Fs] = forceFrame(hist,f,forceType)

    % Both pressure and shear are cell-centered
    Fp = double(hist.F_pressure(:,:,:,f));
    Fs = double(hist.F_shear(:,:,:,f));

    if forceType == "shear"
        Fp(:) = 0;
    elseif forceType == "pressure"
        Fs(:) = 0;
    end

    Fp(~isfinite(Fp)) = 0;
    Fs(~isfinite(Fs)) = 0;
end


function s = sampleSpeed(U,XS,YS,smooth,slip,solid,solidSlip)

    if smooth

        V = getV(permute(U,[2 1 3]), ...
            XS,YS,slip,solid,solidSlip);

        s = hypot(V(:,:,1),V(:,:,2));

    else

        [uc,vc] = cellVelocity(U);

        s = hypot(uc,vc);

    end
end
