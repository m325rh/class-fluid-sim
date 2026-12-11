classdef FrameCanvas < handle
%FRAMECANVAS  fast video frames, painted straight into pixels
%   Capturing a MATLAB figure (getframe) costs 50-200 ms per frame, which made
%   the videos ~80x slower than the simulation. Instead, the figure (axes, ticks,
%   labels, colour bar) is drawn and captured ONCE as a template, and each frame
%   paints the plot area, arrows and title directly into the image array.
%
%   c = FrameCanvas(fig, ax, nx, ny, width)  fig/ax fully styled (limits,
%                                            colormap, clim, colour bar, labels)
%   c.newFrame()                             start from the template
%   c.paintCells(values, map, clim, nanRGB)  one flat colour per grid cell
%   c.paintSmooth(values, xs, ys, map, clim) values sampled at (xs, ys) in cell
%                                            units, bilinear in between
%   c.paintMask(mask, rgb)                   colour whole cells, e.g. solids
%   A = c.interpolate(values, xs, ys)        values at every plot pixel (bilinear)
%   c.paintImage(img)                        plot-area RGB image, 0..1
%   c.drawArrows(X, Y, DU, DV, rgb, widthPx, outlinePx)
%                                            arrows centred on (X,Y) [m], each
%                                            spanning (DU,DV) [m]; NaN = none; rgb is
%                                            one colour or one row per arrow;
%                                            optional black outline outlinePx wide
%   c.drawArrows(..., outlinePx, outlineRGB, headMaxPx)
%                                            heads at most headMaxPx long (default:
%                                            always 30% of the arrow)
%   c.drawLine(X, Y, rgb, widthPx)           polyline through (X,Y) [m]; NaN breaks it
%   c.setTitle("t = 0.10 s")
%   writeVideo(writer, c.Frame)
    properties
        Frame                      %uint8 H x W x 3, the frame being built
    end
    properties (SetAccess = private)
        Template                   %uint8 H x W x 3: axes, ticks, labels, colour bar
        Rows                       %image rows of the plot area (top to bottom)
        Cols                       %image columns of the plot area (left to right)
        Scale                      %image pixels per figure pixel (2 on a Retina screen)
        PxPerM                     %image pixels per metre
        Lx                         %plot area width [m]
        Ly                         %plot area height [m]
        Xcell                      %x of each plot column's centre, in cell units
        Ycell                      %y of each plot row's centre, in cell units (top to bottom)
        CellCol                    %grid column under each plot column
        CellRow                    %grid row (1 = bottom) under each plot row
        TitleBase                  %image row of the title's baseline
        TitleMid                   %image column of the title's centre
        Glyphs                     %Glyphs{double(ch)} = ink coverage 0..1 of that character
        GlyphBase                  %baseline row inside every glyph
        Wx                         %sparse interpolation: sample columns -> plot columns
        Wy                         %sparse interpolation: sample rows -> plot rows
        WKey = ""                  %which sample grid Wx, Wy were built for
    end

    methods
        function c = FrameCanvas(fig, ax, nx, ny, width)
            c.Lx = nx*width;
            c.Ly = ny*width;
            set(ax.Children, 'Visible', 'off');
            ax.TickDir = 'out';                        %keep ticks out of the painted area
            %capture once with marker colours: magenta plot area, green title
            ax.Color = [1 0 1];
            ttl = title(ax, 't = 0.000 s', 'Color', [0 1 0]);
            F = getframe(fig).cdata;
            c.Scale = size(F, 2)/fig.Position(3);
            F = padFrame(F, fig.Color);                %MP4 needs sizes that are multiples of 16
            mag = F(:,:,1) > 240 & F(:,:,2) < 15 & F(:,:,3) > 240;
            rows = find(any(mag, 2));
            cols = find(any(mag, 1));
            if isempty(rows)
                error('FrameCanvas:plotArea', 'Could not find the plot area in the captured figure.');
            end
            c.Rows = rows(1):rows(end);
            c.Cols = cols(1):cols(end);
            grn = F(:,:,2) > 200 & F(:,:,1) < 60 & F(:,:,3) < 60;
            grn(c.Rows(1):end, :) = false;             %the title sits above the plot
            trows = find(any(grn, 2));
            tcols = find(any(grn, 1));
            c.TitleBase = trows(end);
            c.TitleMid = round((tcols(1) + tcols(end))/2);

            %the template is the same capture with the markers wiped: the plot
            %area is repainted every frame, and the title is drawn per frame
            bg = uint8(round(255*fig.Color));
            tr = max(1, trows(1) - 3):min(c.Rows(1) - 1, trows(end) + 3);
            tc = max(1, tcols(1) - 3):min(size(F, 2), tcols(end) + 3);
            for k = 1:3
                F(tr, tc, k) = bg(k);
                F(c.Rows, c.Cols, k) = 255;
            end
            %edge pixels where the magenta blended into the box line: make them
            %box line (black), or a faint pink outline would show in every frame
            rr = max(1, c.Rows(1) - 3):min(size(F, 1), c.Rows(end) + 3);
            cc = max(1, c.Cols(1) - 3):min(size(F, 2), c.Cols(end) + 3);
            ring = double(F(rr, cc, :));
            tint = ring(:,:,1) > ring(:,:,2) + 30 & ring(:,:,3) > ring(:,:,2) + 30;
            for k = 1:3
                ch = F(rr, cc, k);
                ch(tint) = 0;
                F(rr, cc, k) = ch;
            end
            c.Template = F;
            c.Frame = F;

            %where every plot pixel sits in the grid
            nR = numel(c.Rows);
            nC = numel(c.Cols);
            c.PxPerM = nC/c.Lx;
            c.Xcell = ((1:nC) - 0.5)/nC*nx;
            c.Ycell = ny - ((1:nR)' - 0.5)/nR*ny;
            c.CellCol = min(nx, floor(c.Xcell) + 1);
            c.CellRow = min(ny, floor(c.Ycell) + 1);

            %rendering the font takes a capture of its own, so keep it for next time
            key = sprintf('%s|%g|%s|%g', ttl.FontName, ttl.FontSize, ttl.FontWeight, c.Scale);
            cached = glyphCache(key);
            if isempty(cached)
                c.makeGlyphs(ttl.FontName, ttl.FontSize, ttl.FontWeight);
                glyphCache(key, {c.Glyphs, c.GlyphBase});
            else
                c.Glyphs = cached{1};
                c.GlyphBase = cached{2};
            end
        end

        function newFrame(c)
            c.Frame = c.Template;
        end

        function paintCells(c, values, map, cl, nanRGB)
            %one flat colour per grid cell; values is ny x nx (row 1 = bottom)
            if nargin < 5, nanRGB = [1 0 1]; end      %magenta: NaN means the run blew up
            c.paint(values(c.CellRow, c.CellCol), map, cl, nanRGB);
        end

        function paintSmooth(c, values, xs, ys, map, cl)
            %values sampled at x = xs, y = ys (cell units, increasing); bilinear between.
            %bilinear interpolation is two 1-D interpolations, i.e. two sparse
            %matrix products, built once and reused for every frame
            c.paint(c.interpolate(values, xs, ys), map, cl, [1 0 1]); %magenta = NaN (blown-up run)
        end

        function A = interpolate(c, values, xs, ys)
            %values sampled at x = xs, y = ys (cell units, increasing) -> the value
            %at every plot pixel, bilinear in between (nearest edge value outside).
            %bilinear interpolation is two 1-D interpolations, i.e. two sparse
            %matrix products, built once and reused for every frame
            key = sprintf('%d %g %g %d %g %g', numel(xs), xs(1), xs(end), numel(ys), ys(1), ys(end));
            if ~strcmp(c.WKey, key)
                c.Wx = interpMatrix(xs, c.Xcell);
                c.Wy = interpMatrix(ys, c.Ycell);
                c.WKey = key;
            end
            A = full(c.Wy*(double(values)*c.Wx.'));
        end

        function paintImage(c, img)
            %img: numel(Rows) x numel(Cols) x 3, colours 0..1 (clipped)
            c.Frame(c.Rows, c.Cols, :) = uint8(255*min(max(img, 0), 1));
        end

        function paintMask(c, mask, rgb)
            %colour every pixel of the grid cells where mask (ny x nx) is true
            M = mask(c.CellRow, c.CellCol);
            if ~any(M(:)), return; end
            region = c.Frame(c.Rows, c.Cols, :);
            for k = 1:3
                ch = region(:,:,k);
                ch(M) = uint8(255*rgb(k));
                region(:,:,k) = ch;
            end
            c.Frame(c.Rows, c.Cols, :) = region;
        end

        function drawArrows(c, X, Y, DU, DV, rgb, widthPx, outlinePx, outlineRGB, headMaxPx)
            %anti-aliased arrows centred on (X, Y) [m], each spanning (DU, DV) [m]
            %rgb: one colour [r g b], or numel(X) x 3 (one colour per arrow)
            %outlinePx > 0 adds an outline that wide (colour outlineRGB, default
            %black) on each side, drawn in the same pass
            %headMaxPx caps the head length (image px), so long arrows packed
            %closely side by side keep narrow heads
            if nargin < 8, outlinePx = 0; end
            if nargin < 9 || isempty(outlineRGB), outlineRGB = [0 0 0]; end
            if nargin < 10, headMaxPx = Inf; end
            X = X(:);  Y = Y(:);  DU = DU(:);  DV = DV(:);  %columns, even for a single row of arrows
            ok = isfinite(DU) & isfinite(DV) & isfinite(X) & isfinite(Y) & hypot(DU, DV) > 0;
            if ~any(ok(:)), return; end
            na = nnz(ok);
            if size(rgb, 1) > 1, rgb = rgb(ok(:), :); else, rgb = repmat(rgb, na, 1); end
            col = c.Cols(1) - 0.5 + X(ok)*c.PxPerM;    %image coordinates,
            row = c.Rows(1) - 0.5 + (c.Ly - Y(ok))*c.PxPerM; %rows grow downward
            du = DU(ok)*c.PxPerM;
            dv = -DV(ok)*c.PxPerM;
            len = hypot(du, dv);
            ux = du./len;
            uy = dv./len;
            tipC = col + du/2;   tipR = row + dv/2;
            tailC = col - du/2;  tailR = row - dv/2;
            hl = min(0.3*len, headMaxPx);              %arrow head length
            ca = cosd(25);  sa = sind(25);
            b1C = tipC - hl.*(ca*ux - sa*uy);  b1R = tipR - hl.*(sa*ux + ca*uy);
            b2C = tipC - hl.*(ca*ux + sa*uy);  b2R = tipR - hl.*(-sa*ux + ca*uy);

            %each arrow is 3 strokes (shaft + 2 head barbs); sample every stroke
            %on a fine grid (4 samples per pixel) and add up how much of each
            %pixel it covers -> anti-aliased lines at a fraction of the cost.
            %shafts and barbs are sampled separately (barbs are much shorter)
            rc = widthPx/2;                            %coloured core half-width
            r = rc + outlinePx;                        %full half-width
            id = (1:na)';
            [i1, w1, o1, e1] = c.strokeSamples(tailC, tailR, tipC, tipR, id, r, rc);
            [i2, w2, o2, e2] = c.strokeSamples([b1C; b2C], [b1R; b2R], [tipC; tipC], [tipR; tipR], [id; id], r, rc);
            idx = [i1; i2];  wt = [w1; w2];
            if isempty(idx), return; end               %every arrow is off screen

            %add up the samples landing in each pixel
            [idx, ord] = sort(idx);
            first = [true; diff(idx) ~= 0];
            g = cumsum(first);
            u = idx(first);
            wt = wt(ord);
            cov = accumarray(g, wt);
            [H, W, ~] = size(c.Frame);
            if outlinePx == 0 && size(unique(rgb, 'rows'), 1) == 1
                c.blendPixels(u, min(cov, 1), rgb(1, :), H*W);
                return
            end
            %outline first (everything the arrow covers), then the coloured core
            %on top, so where strokes cross the core always wins
            c.blendPixels(u, min(cov, 1), outlineRGB, H*W);
            core = ~[e1; e2];
            core = core(ord);
            wc = wt.*core;
            covCore = accumarray(g, wc);
            on = covCore > 0;
            owner = [o1; o2];
            owner = owner(ord);
            pix = zeros(nnz(on), 3);
            for k = 1:3
                ck = accumarray(g, wc.*rgb(owner, k));
                pix(:, k) = ck(on)./covCore(on);       %coverage-weighted mean colour
            end
            c.blendColours(u(on), min(covCore(on), 1), pix, H*W);
        end

        function drawLine(c, X, Y, rgb, widthPx)
            %anti-aliased polyline through the points (X, Y) [m]; a NaN breaks it
            X = X(:);  Y = Y(:);
            col = c.Cols(1) - 0.5 + X*c.PxPerM;
            row = c.Rows(1) - 0.5 + (c.Ly - Y)*c.PxPerM;
            seg = find(isfinite(col(1:end-1) + row(1:end-1) + col(2:end) + row(2:end)));
            if isempty(seg), return; end
            r = widthPx/2;
            [idx, wt] = c.strokeSamples(col(seg), row(seg), col(seg+1), row(seg+1), seg, r, r);
            if isempty(idx), return; end
            [u, ~, g] = unique(idx);
            cov = accumarray(g, wt);
            [H, W, ~] = size(c.Frame);
            c.blendPixels(u, min(cov, 1), rgb, H*W);
        end

        function setTitle(c, str)
            str = char(str);
            parts = cell(1, numel(str));
            for k = 1:numel(str)
                code = double(str(k));
                g = [];
                if code <= numel(c.Glyphs), g = c.Glyphs{code}; end
                if isempty(g), g = c.Glyphs{double('?')}; end
                parts{k} = g;
            end
            strip = [parts{:}];
            [h, w] = size(strip);
            rr = c.TitleBase - c.GlyphBase + (1:h);
            cc = c.TitleMid - floor(w/2) + (1:w);
            [H, W, ~] = size(c.Frame);
            okR = rr >= 1 & rr <= H;
            okC = cc >= 1 & cc <= W;
            [R, C] = ndgrid(rr(okR), cc(okC));
            a = strip(okR, okC);
            on = a > 0;
            c.blendPixels(R(on) + (C(on) - 1)*H, a(on), [0 0 0], H*W);
        end
    end

    methods (Access = private)
        function paint(c, P, map, cl, nanRGB)
            n = size(map, 1);
            idx = round((P - cl(1))/(cl(2) - cl(1))*(n - 1)) + 1;
            idx = min(max(idx, 1), n);
            idx(isnan(P)) = n + 1;
            lut = uint8(round(255*[map; nanRGB(:)']));
            c.Frame(c.Rows, c.Cols, :) = reshape(lut(idx, :), [size(P) 3]);
        end

        function [idx, wt, owner, edge] = strokeSamples(c, AC, AR, BC, BR, arrowId, r, rc)
            %sample points covering strokes A->B (image coords) of half-width r,
            %extended by r behind A but ending exactly at B (the arrow tip), so the
            %strokes meeting at the tip make a point, not a knob. Each sample
            %carries the pixel area it stands for; edge = sample lies outside the
            %core half-width rc
            %strokes are first trimmed to the frame: every stroke gets as many
            %samples as the longest one, so one huge arrow (a force spike) would
            %otherwise ask for tens of GB of samples that all land off screen
            [AC, AR, BC, BR, inView] = c.clipToFrame(AC, AR, BC, BR, r + 2);
            arrowId = arrowId(inView);
            if isempty(AC)
                idx = zeros(0, 1);  wt = zeros(0, 1);  owner = zeros(0, 1);  edge = false(0, 1);
                return
            end
            sl = max(hypot(BC - AC, BR - AR), 1e-9);              %stroke lengths
            tC = (BC - AC)./sl;   tR = (BR - AR)./sl;             %along
            nC = -tR;             nR = tC;                        %across
            Ki = ceil(2*(sl + 2*r)) + 1;                          %samples along each stroke,
            K = max(Ki);                                          %~0.5 px apart on every stroke
            s = (0:K-1)';                                         %(a short stroke sampled as
            w = reshape((-r + 0.25):0.5:(r - 0.25), 1, []);       %finely as the longest one
            if isempty(w), w = 0; end                             %would show a dashed beat)
            m = numel(sl);
            pg = @(v) reshape(v, 1, 1, m);
            sl3 = pg(sl + r);
            step = sl3./pg(Ki - 1);                               %sample spacing [px]
            along = s.*step - r;                                  %K x 1 x m
            PR = round(pg(AR) + along.*pg(tR) + w.*pg(nR));       %K x nw x m
            PC = round(pg(AC) + along.*pg(tC) + w.*pg(nC));
            keep = PR >= c.Rows(1) & PR <= c.Rows(end) & PC >= c.Cols(1) & PC <= c.Cols(end) ...
                   & s <= pg(Ki - 1);                             %past a stroke's own end
            H = size(c.Frame, 1);
            idx = PR(keep) + (PC(keep) - 1)*H;
            wt = repmat(step*0.5, K, numel(w));                   %area of each sample [px^2]
            wt = wt(keep);
            owner = repmat(pg(arrowId), K, numel(w));
            owner = owner(keep);
            edge = repmat(abs(w) > rc, K, 1, m);
            edge = edge(keep);
        end

        function [AC, AR, BC, BR, inView] = clipToFrame(c, AC, AR, BC, BR, margin)
            %trim segments A->B to the frame's drawing area plus margin px
            %(Liang-Barsky); inView = segments with any part left inside
            AC = AC(:);  AR = AR(:);  BC = BC(:);  BR = BR(:);
            dC = BC - AC;  dR = BR - AR;
            p = [-dC, dC, -dR, dR];
            q = [AC - (c.Cols(1) - margin), (c.Cols(end) + margin) - AC, ...
                 AR - (c.Rows(1) - margin), (c.Rows(end) + margin) - AR];
            t0 = zeros(size(AC));  t1 = ones(size(AC));
            inView = true(size(AC));
            for k = 1:4
                par = p(:, k) == 0;
                inView(par & q(:, k) < 0) = false;          %parallel to this edge and outside it
                t = q(:, k)./p(:, k);
                enter = ~par & p(:, k) < 0;
                leave = ~par & p(:, k) > 0;
                t0(enter) = max(t0(enter), t(enter));
                t1(leave) = min(t1(leave), t(leave));
            end
            inView = inView & t0 <= t1;
            t0 = t0(inView);  t1 = t1(inView);
            dC = dC(inView);  dR = dR(inView);
            aC = AC(inView);  aR = AR(inView);
            AC = aC + t0.*dC;  AR = aR + t0.*dR;
            BC = aC + t1.*dC;  BR = aR + t1.*dR;
        end

        function blendPixels(c, idx, a, rgb, HW)
            %mix colour rgb into the pixels at linear index idx with coverage a
            for k = 1:3
                v = double(c.Frame(idx + (k-1)*HW));
                c.Frame(idx + (k-1)*HW) = uint8(v.*(1 - a) + 255*rgb(k)*a);
            end
        end

        function blendColours(c, idx, a, rgb, HW)
            %like blendPixels, with a different colour (row of rgb) per pixel
            for k = 1:3
                v = double(c.Frame(idx + (k-1)*HW));
                c.Frame(idx + (k-1)*HW) = uint8(v.*(1 - a) + 255*rgb(:, k).*a);
            end
        end

        function makeGlyphs(c, fontName, fontSize, fontWeight)
            %render every printable character once, keep its ink as a small image
            chars = char(32:126);
            n = numel(chars);
            cellW = ceil(2.5*fontSize);
            gf = figure('Visible', 'off', 'Color', 'w', 'Position', [0 0 n*cellW 4*cellW]);
            try, gf.Theme = "light"; end %#ok<TRYNC>
            gax = axes(gf, 'Position', [0 0 1 1], 'XLim', [0 n], 'YLim', [0 4], 'Visible', 'off');
            for k = 1:n
                text(gax, k - 0.5, 1.5, chars(k), 'FontName', fontName, 'FontSize', fontSize, ...
                     'FontWeight', fontWeight, 'Color', 'k', 'Interpreter', 'none', ...
                     'HorizontalAlignment', 'center', 'VerticalAlignment', 'baseline');
            end
            G = getframe(gf).cdata;
            close(gf);
            ink = 1 - double(min(G, [], 3))/255;
            [H, W] = size(ink);
            base = round(H*(1 - 1.5/4));               %image row of the baseline
            inkRows = find(any(ink > 0.02, 2));
            win = inkRows(1):inkRows(end);             %same rows for every glyph
            c.GlyphBase = base - win(1) + 1;
            gap = max(1, round(0.08*fontSize*c.Scale));
            half = floor(W/n/2) - 1;
            c.Glyphs = cell(1, 126);
            for k = 1:n
                mid = round((k - 0.5)/n*W);
                g = ink(win, max(1, mid - half):min(W, mid + half));
                used = find(any(g > 0.02, 1));
                if isempty(used)                       %space
                    g = zeros(numel(win), round(0.3*fontSize*c.Scale));
                else
                    g = [g(:, used(1):used(end)), zeros(numel(win), gap)];
                end
                c.Glyphs{double(chars(k))} = g;
            end
        end
    end
end

function W = interpMatrix(g, q)
    %sparse matrix W so that W*f linearly interpolates f (sampled at increasing
    %points g) at the points q; points outside g take the nearest end value
    g = g(:);
    q = min(max(q(:), g(1)), g(end));
    k = interp1(g, (1:numel(g))', q);          %fractional index of each query
    i0 = min(floor(k), numel(g) - 1);
    f = k - i0;
    m = numel(q);
    W = sparse([1:m, 1:m]', [i0; i0 + 1], [1 - f; f], m, numel(g));
end

function out = glyphCache(key, value)
    %rendered fonts, kept between videos in the same MATLAB session
    persistent store
    if isempty(store), store = containers.Map(); end
    out = [];
    if nargin > 1
        store(key) = value;
    elseif isKey(store, key)
        out = store(key);
    end
end
