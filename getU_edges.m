function U_solid=getU_edges(U, solid)
    %given the boolean matrix of cells solid, get the number of solid cells
    %that each edge borders. 1 means perimeter, 2 means internal

    [nx, ny]=size(solid);
    x_solid = zeros(nx+1, ny);
    x_solid(1:end-1, :) = x_solid(1:end-1, :) + solid; %incoming horizontal
    x_solid(2:end, :)   = x_solid(2:end, :)   + solid; %outgoing horizontal
    
    y_solid = zeros(nx, ny+1);
    y_solid(:, 1:end-1) = y_solid(:, 1:end-1) + solid; %incoming vertical
    y_solid(:, 2:end)   = y_solid(:, 2:end)   + solid; %outgoing vertical
    
    U_solid = cat(3, [x_solid, zeros(nx+1, 1, 'uint8')], [y_solid; zeros(1, ny+1, 'uint8')]);
end