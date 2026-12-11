function [uc, vc] = cellVelocity(U)
%CELLVELOCITY  average the MAC face velocities to the centre of each cell
%   [uc, vc] = cellVelocity(U)
%   U in screen order (y, x), see screenLayout: uc (horizontal) and vc (vertical)
%   are ny x nx
    uc = 0.5*(U(1:end-1,1:end-1,1) + U(1:end-1,2:end,1));   %left + right face
    vc = 0.5*(U(1:end-1,1:end-1,2) + U(2:end,1:end-1,2));   %bottom + top face
end
