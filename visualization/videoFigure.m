function [fig, ax, cb] = videoFigure(L, nx, ny, width, map, cl, cbLabel)
%VIDEOFIGURE  the hidden template figure a video is painted onto
%   [fig, ax, cb] = videoFigure(L, nx, ny, width, map, cl, cbLabel)
%   L from videoLayout; map/cl/cbLabel set the colour bar (map = [] for no
%   colour bar, cb is then []). Axes, limits and labels are set; the caller
%   hands fig and ax to FrameCanvas.
    fig = figure('Visible', 'off', 'Color', 'w', 'Units', 'pixels', 'Position', L.figPos);
    try, fig.Theme = "light"; end %#ok<TRYNC> same look whatever MATLAB's theme is
    ax = axes(fig, 'Units', 'pixels');
    set(ax, 'DataAspectRatio', [1 1 1], 'Layer', 'top', 'Box', 'on');
    xlim(ax, [0 nx*width]);
    ylim(ax, [0 ny*width]);
    xlabel(ax, 'x [m]');
    ylabel(ax, 'y [m]');
    cb = [];
    if ~isempty(map)
        colormap(ax, map);
        clim(ax, cl);
        cb = colorbar(ax, L.cbLocation);
        cb.Label.String = cbLabel;
        cb.Units = 'pixels';
        cb.Position = L.cbPos;                     %fixed place, so the axes keep their size
    end
    ax.Position = L.axPos;
end
