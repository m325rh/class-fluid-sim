function L = videoLayout(nx, ny, maxArrows)
%VIDEOLAYOUT  figure size and placement for a video, fitted to the box's shape
%   L = videoLayout(nx, ny, maxArrows)
%   the plot area keeps the box's true shape (1 m across = 1 m up) and is as big
%   as fits: up to 640 x 640 px for square-ish boxes, up to 1300 px wide for long
%   ones (a tube). Long boxes get the colour bar underneath instead of beside, so
%   it doesn't eat the width. All sizes are figure pixels (x2 in the video on a
%   Retina screen).
%
%   L.pxPerCell   plot pixels per grid cell
%   L.arrowStep   cells between arrows: an arrow every ~640/maxArrows px, so
%                 maxArrows is how many fit across a 640 px plot (a square box), and a
%                 long tube gets more arrows at the same spacing
%   L.figPos, L.axPos, L.cbPos, L.cbLocation   used by videoFigure
    if nargin < 3, maxArrows = 25; end
    L.wide = nx/ny >= 1.8;
    if L.wide
        maxW = 1300; maxH = 520;
    else
        maxW = 640;  maxH = 640;
    end
    L.pxPerCell = min(maxW/nx, maxH/ny);
    w = max(round(nx*L.pxPerCell), 1);
    h = max(round(ny*L.pxPerCell), 1);
    L.pxPerCell = w/nx;

    left = 75; right = 30; top = 40;                   %tick labels + y label, title
    if L.wide
        %colour bar under the x label: bar 14 px tall, its ticks and label below it
        cbBottom = 50; cbH = 14;
        bottom = cbBottom + cbH + 60;                  %x tick labels + x label above the bar
        figW = left + w + right;
        figH = bottom + h + top;
        L.cbPos = [left + 0.15*w, cbBottom, 0.7*w, cbH];
        L.cbLocation = 'southoutside';
    else
        bottom = 60;
        cbW = 16;
        figW = left + w + 22 + cbW + 80;               %gap, bar, its tick labels and label
        figH = bottom + h + top;
        L.cbPos = [left + w + 22, bottom, cbW, h];
        L.cbLocation = 'eastoutside';
    end
    %room for the title on very narrow boxes; even sizes (FrameCanvas pads the
    %captured frame to a multiple of 16 px, which the MP4 encoder needs)
    extra = max(0, 460 - figW);
    figW = 2*ceil((figW + extra)/2);
    figH = 2*ceil(figH/2);
    left = left + floor(extra/2);
    L.cbPos(1) = L.cbPos(1) + floor(extra/2);
    L.figPos = [100 100 figW figH];
    L.axPos = [left bottom w h];
    L.arrowStep = max(1, ceil(640/maxArrows/L.pxPerCell));
end
