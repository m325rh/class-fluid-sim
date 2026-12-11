function U=enforce_internal_U(U, solid, solidSlip)
    sS = 1; if ~solidSlip, sS = -1; end


    %soilds
    U_solid = getU_edges(U, solid);
    U(U_solid >= 1) = 0;

    % If Usolid==2, U(i,j,1)=U(i,j+1,1)+U(i,j-1,1)
    % U(i,j,2)=U(i+1,j,2)+U(i-1,j,2)
    %this all happens at once and gets the right velocity values for the
    %inside of the solid (I hope)
    x_sum = conv2(U(:, :, 1), sS*[1, 0, 1], 'same');
    y_sum = conv2(U(:, :, 2), sS*[1; 0; 1], 'same');
    U(cat(3, U_solid(:, :, 1) == 2, U_solid(:, :, 2) == 2)) = [x_sum(U_solid(:, :, 1) == 2); y_sum(U_solid(:, :, 2) == 2)];

end