function V=getV(U, x_pos,y_pos)
    %turn into coords
    %truncate to integers
    %get edges next to that cell's velocity
    %take weighted average
    Ux=U(1:end-1,:,1);
    Uy=U(:,1:end-1,2);
    Ux=slipInterpolation(Ux, x_pos+0.5, y_pos+1);
    Uy=slipInterpolation(Uy, x_pos+1, y_pos+0.5);
    V=cat(3, Ux, Uy);
end

function U=slipInterpolation(U,row,col)
    row=min(max(row, 1), size(U,1));
    col=min(max(col, 1), size(U,2));
    U=interp2(U,col, row);
end