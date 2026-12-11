function formatFieldAxes(ax, width, nx, ny, cl, titleStr, cbLabel, solid)
%FORMATFIELDAXES  shared look for every field plot
%   row 1 at the bottom (y points up), equal aspect, box-sized limits,
%   fixed colour limits, colorbar, and solid cells drawn in grey
    if ~isempty(solid) && any(solid(:))
        xc = ((1:nx)-0.5)*width;
        yc = ((1:ny)-0.5)*width;
        hold(ax, 'on');
        image(ax, xc, yc, repmat(reshape([0.45 0.45 0.45],1,1,3), ny, nx), ...
              'AlphaData', double(solid));
    end
    hold(ax, 'off');
    set(ax, 'YDir', 'normal', 'DataAspectRatio', [1 1 1], 'Layer', 'top', 'Box', 'on');
    xlim(ax, [0 nx*width]);
    ylim(ax, [0 ny*width]);
    clim(ax, cl);
    cb = colorbar(ax);
    cb.Label.String = cbLabel;
    xlabel(ax, 'x [m]');
    ylabel(ax, 'y [m]');
    title(ax, titleStr);
end
