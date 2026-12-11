function V=getV(U, x, y, wallSlip, solid, solidSlip)
%Get velocity at an exact point using bilinear interpolation

    sW = 1; if ~wallSlip, sW = -1; end %slip or no-slip condition


    %walls
    %velocity on the outside edge is either negative to average the vel to
    %zero in no slip condition or the same as inside if yes slip
    Ux = U(:,1:end-1,1);
    Ux = [sW*Ux(:,1), Ux, sW*Ux(:,end)];%pad horizontal vels

    Uy = U(1:end-1,:,2);
    Uy = [sW*Uy(1,:); Uy; sW*Uy(end,:)]; %pad vertical vels
    



    V=cat(3, interpClamp(Ux, x+1, y+1.5), interpClamp(Uy, x+1.5, y+1));
  end

  function F=interpClamp(F,row,col) %enforce clamping for velocities out of box
      row=min(max(row,1),size(F,1));
      col=min(max(col,1),size(F,2));
      F=interp2(F,col,row);
  end