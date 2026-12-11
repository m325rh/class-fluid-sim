function renderSimulation(hist, opts)
%RENDERSIMULATION  play back (or save as a video) a run recorded by sim_main
%   renderSimulation(hist)
%   renderSimulation(hist, Style="discrete")        %blocks + arrows instead of smooth
%   renderSimulation(hist, ShowPressure=false)      %velocity only
%   renderSimulation(hist, Frames=1:2:numel(hist.t))
%   renderSimulation(hist, VideoFile="run")         %write a video (to videoFolder()) instead of pausing
%
%   hist needs fields U (nx+1 x ny+1 x 2 x nFrames), P (nx x ny x nFrames),
%   t (1 x nFrames), width, solid (nx x ny); arrays are (x, y) like the simulation
    arguments
        hist struct
        opts.Style {mustBeMember(opts.Style, ["smooth", "discrete"])} = "smooth"
        opts.ShowPressure = true
        opts.Frames = 1:numel(hist.t)
        opts.FPS = 20
        opts.VideoFile = ""
    end
    width = hist.width;
    solid = hist.solid;
    frames = opts.Frames;
    [slip, solidSlip] = runConditions(hist);           %wall and solid conditions for getV

    %fixed colour limits for the whole run, so a colour means the same speed
    %(or pressure) in every frame instead of rescaling each time
    vmax = max(max(abs(hist.U(:,:,:,frames)), [], 'all'), eps);
    pmax = eps;
    for f = frames
        p = hist.P(:,:,f);
        p = p - mean(p(~solid));
        pmax = max(pmax, max(abs(p(~solid))));
    end

    fig = figure('Color', 'w', 'Position', [100 100 1100 450]);
    if opts.ShowPressure
        tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact');
        axV = nexttile(tl);
        axP = nexttile(tl);
    else
        axV = axes(fig);
    end

    writer = [];
    if strlength(opts.VideoFile) > 0
        [writer, file] = openVideo(opts.VideoFile, opts.FPS);   %saved in videoFolder()
        cleanup = onCleanup(@() close(writer)); %#ok<NASGU> closes the file even on error
        fprintf('writing %s\n', file);
    end

    for f = frames
        Uf = double(hist.U(:,:,:,f));
        label = sprintf('velocity, t = %.3f s', hist.t(f));
        if opts.Style == "smooth"
            plotVelocitySmooth(Uf, width, Axes=axV, CLim=[0 vmax], Solid=solid, Title=label, ...
                               Slip=slip, SolidSlip=solidSlip);
        else
            plotVelocityDiscrete(Uf, width, Axes=axV, CLim=[0 vmax], Solid=solid, Title=label);
        end
        if opts.ShowPressure
            plotPressure(double(hist.P(:,:,f)), width, Axes=axP, CLim=[-pmax pmax], ...
                         Solid=solid, Title=sprintf('pressure, t = %.3f s', hist.t(f)));
        end
        drawnow;
        if isempty(writer)
            pause(1/opts.FPS);
        else
            writeVideo(writer, padFrame(getframe(fig).cdata, fig.Color)); %MP4 needs multiples of 16
        end
    end
end
