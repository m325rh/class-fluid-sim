function [F_pressure, F_shear]=get_F_cell(P, U, width, solid, mu)
    %pressure forces
    solid_left=circshift(solid, -1, 1);%cells to the left of a solid cell
    solid_right=circshift(solid, 1, 1);%cells to the right of a solid cell
    solid_bottom=circshift(solid, -1, 2);%cells below a solid cell
    solid_top=circshift(solid, 1, 2);%cells above a solid cell

    F_pressure=zeros([size(P), 2]);
    F_pressure(:,:,1)=circshift(P.*solid_left, 1, 1)-circshift(P.*solid_right, -1, 1);
    F_pressure(:,:,2)=circshift(P.*solid_bottom, 1, 2)-circshift(P.*solid_top, -1, 2);
    F_pressure=F_pressure*width;


    %shear forces
    U_truncate=U(1:end-1, 1:end-1, :);
    F_shear=zeros([size(P), 2]);
    F_shear(:,:,1)=-(U_truncate(:,:,1).*solid)*2*mu;
    F_shear(:,:,2)=-(U_truncate(:,:,2).*solid)*2*mu;

end