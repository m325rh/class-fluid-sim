function plotStreamlines(hist, opts)
%PLOTSTREAMLINES  streamlines of the last frame over the speed, saved as an image
%   plotStreamlines(hist)                       streamlines.png in videoFolder()
%   plotStreamlines(hist, File="a/b.png", Frame=100)
%   evenly spaced streamlines (streamslice) show attached flow, a closed
%   recirculation bubble behind a body (the fixed vortex pair), or the wavy
%   wake of a vortex street. Also saves a zoom on the body (<name>_zoom.png).
    arguments
        hist struct
        opts.File string = "streamlines.png"
        opts.Frame = numel(hist.t)
        opts.Density (1,1) double = 3
    end
    file = opts.File;
    [folder, base, ext] = fileparts(file);
    if ~(startsWith(folder, ["/", "\", "~"]) || contains(folder, ":"))
        folder = fullfile(string(videoFolder()), folder);
    end
    if ~isfolder(folder), mkdir(folder); end
    if ext == "", ext = ".png"; end

    h = screenLayout(hist);
    w = h.width;
    [uc, vc] = cellVelocity(double(h.U(:,:,:,opts.Frame)));
    [ny, nx] = size(uc);
    x = ((1:nx) - 0.5)*w;  y = ((1:ny) - 0.5)*w;
    [X, Y] = meshgrid(x, y);
    uc(h.solid) = 0;  vc(h.solid) = 0;
    sp = hypot(uc, vc);  sp(h.solid) = NaN;

    [rr, cc] = find(h.solid);
    span = max([max(cc) - min(cc), max(rr) - min(rr)]) + 1;   %body size in cells
    views = {[0 nx*w 0 ny*w], ...
             [max(0, (min(cc) - 1.5*span)*w), min(nx, max(cc) + 4*span)*w, ...
              max(0, (min(rr) - 1.5*span)*w), min(ny, max(rr) + 1.5*span)*w]};
    names = [base, base + "_zoom"];
    for k = 1:2
        fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1400 600]);
        try, fig.Theme = "light"; end %#ok<TRYNC>
        ax = axes(fig);
        imagesc(ax, x, y, sp, 'AlphaData', ~isnan(sp));
        set(ax, 'YDir', 'normal', 'DataAspectRatio', [1 1 1]);
        colormap(ax, parula);  cb = colorbar(ax);  cb.Label.String = 'speed [m/s]';
        hold(ax, 'on');
        v = views{k};
        inView = X >= v(1) & X <= v(2) & Y >= v(3) & Y <= v(4);
        cols = any(inView, 1);  rows = any(inView, 2);
        dens = opts.Density*(1 + (k == 2));
        hs = streamslice(ax, X(rows, cols), Y(rows, cols), uc(rows, cols), vc(rows, cols), dens);
        set(hs, 'Color', 'k', 'LineWidth', 0.6);
        contourf(ax, X, Y, double(h.solid), [0.5 0.5], 'FaceColor', [0.45 0.45 0.45], 'LineStyle', 'none');
        axis(ax, v);
        xlabel(ax, 'x [m]');  ylabel(ax, 'y [m]');
        title(ax, sprintf('streamlines at t = %.3f s', h.t(opts.Frame)));
        exportgraphics(fig, fullfile(folder, names(k) + ext), 'Resolution', 150);
        close(fig);
    end
    fprintf('streamlines: %s\n', fullfile(folder, base + ext));
end
