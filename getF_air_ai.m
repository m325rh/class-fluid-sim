function [F_pressure, F_shear]=getF_air_ai(U, P, solid, width, mu)
    %forces from the fluid on the solid
    
    U_solid=getU_edges(U, solid);
    U_perim_edges=U_solid==1;
    
    n_x_edges=size(U, 1);
    n_y_edges=size(U, 2);
    
    %create perimeter masks for the inside faces, one solid neighbour
    x_edges=U_perim_edges(2:end-1, 1:end-1, 1);%x faces 2..nx, (nx-1, ny)
    y_edges=U_perim_edges(1:end-1, 2:end-1, 2);%y faces 2..ny, (nx, ny-1)
    
    %which side of the face the fluid is on
    fluid_left  =x_edges & solid(2:end, :);%solid on the right
    fluid_right =x_edges & solid(1:end-1, :);%solid on the left
    fluid_below =y_edges & solid(:, 2:end);%solid above
    fluid_above =y_edges & solid(:, 1:end-1);%solid below
    
    %pressure pushes into the solid, so fluid on the left pushes +x and
    %fluid on the right pushes -x. Force = pressure * face area (width)
    Fx_pressure = zeros(n_x_edges, n_y_edges);
    Fy_pressure = zeros(n_x_edges, n_y_edges);
    
    P_left =P(1:end-1, :);
    P_right=P(2:end, :);
    Fx=zeros(size(x_edges));
    Fx(fluid_left) = P_left(fluid_left);
    Fx(fluid_right)=-P_right(fluid_right);
    Fx_pressure(2:end-1, 1:end-1)=Fx*width;
    
    P_below=P(:, 1:end-1);
    P_above=P(:, 2:end);
    Fy=zeros(size(y_edges));
    Fy(fluid_below) = P_below(fluid_below);
    Fy(fluid_above)=-P_above(fluid_above);
    Fy_pressure(1:end-1, 2:end-1)=Fy*width;
    
    
    %find viscous shear
    %the fluid slides along the face: v along x faces, u along y faces.
    %the wall doesn't move and the fluid cell centre is width/2 away, so
    %tau=mu*u/(width/2), times face area width gives 2*mu*u
    u_c=(U(1:end-1, 1:end-1, 1)+U(2:end, 1:end-1, 1))/2;%cell centre velocities
    v_c=(U(1:end-1, 1:end-1, 2)+U(1:end-1, 2:end, 2))/2;
    
    %y shear on the x faces, drags the solid the way the fluid moves
    Fy_shear=zeros(n_x_edges, n_y_edges);
    v_left =v_c(1:end-1, :);
    v_right=v_c(2:end, :);
    Fs=zeros(size(x_edges));
    Fs(fluid_left) =v_left(fluid_left);
    Fs(fluid_right)=v_right(fluid_right);
    Fy_shear(2:end-1, 1:end-1)=2*mu*Fs;
    
    %x shear on the y faces
    Fx_shear=zeros(n_x_edges, n_y_edges);
    u_below=u_c(:, 1:end-1);
    u_above=u_c(:, 2:end);
    Fs=zeros(size(y_edges));
    Fs(fluid_below)=u_below(fluid_below);
    Fs(fluid_above)=u_above(fluid_above);
    Fx_shear(1:end-1, 2:end-1)=2*mu*Fs;
    
    F_pressure=cat(3, Fx_pressure, Fy_pressure);
    F_shear=cat(3, Fx_shear, Fy_shear);
end
