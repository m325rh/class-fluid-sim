function [solid, info] = shapeMask(shape, nx, ny, width, x0, y0, opts)
%SHAPEMASK  solid mask (nx x ny, indexed (x, y)) for a circle or a NACA 4-digit airfoil
%   solid = shapeMask("circle", nx, ny, width, xc, yc, Size=D)
%       circle of diameter D [m], centred at (xc, yc) [m]
%   solid = shapeMask("naca0012", nx, ny, width, xq, yq, Size=c, AoA=8)
%       airfoil of chord c [m], its quarter-chord point at (xq, yq) [m], nose
%       up by AoA degrees (flow goes +x, so positive AoA gives positive lift)
%
%   A cell is solid if its centre is inside the shape. Then every place that is
%   only 1 cell thick along a row or a column (the trailing edge, the tips of a
%   circle on a coarse grid) is thickened to 2 cells, because enforce_internal_U
%   sets an inside face's ghost from its neighbours across the solid, which needs
%   the solid to be at least 2 cells thick. 1-cell fluid gaps are filled too.
%   info.added = how many cells that added.
    arguments
        shape string
        nx (1,1) double
        ny (1,1) double
        width (1,1) double
        x0 (1,1) double
        y0 (1,1) double
        opts.Size (1,1) double
        opts.AoA (1,1) double = 0       %[deg]
    end
    [X, Y] = ndgrid(((1:nx) - 0.5)*width, ((1:ny) - 0.5)*width);   %cell centres, (x, y) order
    shape = lower(shape);
    if shape == "circle"
        solid = hypot(X - x0, Y - y0) <= opts.Size/2;
    elseif startsWith(shape, "naca") && strlength(shape) == 8
        [px, py] = nacaOutline(char(extractAfter(shape, 4)), 400);
        c = opts.Size;
        px = (px - 0.25)*c;  py = py*c;           %about the quarter chord
        a = deg2rad(opts.AoA);                    %nose up = rotate clockwise
        rx = px*cos(a) + py*sin(a);
        ry = -px*sin(a) + py*cos(a);
        near = abs(X - x0) < c & abs(Y - y0) < c;  %only test cells near the airfoil
        solid = false(nx, ny);
        solid(near) = inpolygon(X(near) - x0, Y(near) - y0, rx, ry);
    else
        error('shapeMask:shape', 'unknown shape "%s": use "circle" or "nacaXXXX"', shape);
    end
    n0 = nnz(solid);
    solid = thicken(solid);
    info.added = nnz(solid) - n0;
    info.cells = nnz(solid);
end

function [px, py] = nacaOutline(digits, n)
    %closed outline of a NACA 4-digit airfoil, chord 0..1, round leading edge
    m = (digits(1) - '0')/100;  p = (digits(2) - '0')/10;  t = str2double(digits(3:4))/100;
    beta = linspace(0, pi, n);
    x = (1 - cos(beta))/2;                        %more points near the edges
    yt = 5*t*(0.2969*sqrt(x) - 0.1260*x - 0.3516*x.^2 + 0.2843*x.^3 - 0.1036*x.^4);   %closed TE
    yc = zeros(size(x));  dyc = zeros(size(x));
    if m > 0
        f = x < p;
        yc(f) = m/p^2*(2*p*x(f) - x(f).^2);          dyc(f) = 2*m/p^2*(p - x(f));
        yc(~f) = m/(1-p)^2*(1 - 2*p + 2*p*x(~f) - x(~f).^2);   dyc(~f) = 2*m/(1-p)^2*(p - x(~f));
    end
    th = atan(dyc);
    xu = x - yt.*sin(th);  yu = yc + yt.*cos(th);
    xl = x + yt.*sin(th);  yl = yc - yt.*cos(th);
    px = [xu, fliplr(xl)];  py = [yu, fliplr(yl)];
end

function s = thicken(s)
    %grow every 1-cell-thin run (along x or y) to 2 cells, fill 1-cell gaps; repeat until none
    for iter = 1:100
        changed = false;
        for dim = 1:2
            if dim == 2, s = s.'; end
            prev = [false(1, size(s,2)); s(1:end-1,:)];
            next = [s(2:end,:); false(1, size(s,2))];
            lone = s & ~prev & ~next;                       %solid run of 1 along this direction
            gap = ~s & prev & next;                         %fluid run of 1 between solid
            if any(lone(:)) || any(gap(:))
                changed = true;
                s(gap) = true;
                [i, j] = find(lone);
                for k = 1:numel(i)                          %extend toward the side with more solid
                    up = 0; dn = 0;
                    if i(k) < size(s,1), up = nnz(s(i(k)+1, max(1,j(k)-1):min(end,j(k)+1))); end
                    if i(k) > 1,         dn = nnz(s(i(k)-1, max(1,j(k)-1):min(end,j(k)+1))); end
                    if (up >= dn && i(k) < size(s,1)) || i(k) == 1
                        s(i(k)+1, j(k)) = true;
                    else
                        s(i(k)-1, j(k)) = true;
                    end
                end
            end
            if dim == 2, s = s.'; end
        end
        if ~changed, return; end
    end
    error('shapeMask:thicken', 'could not remove the 1-cell-thin parts');
end
