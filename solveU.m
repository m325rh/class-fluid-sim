function U_new=solveU(U,width,dt, slip, solid, solidSlip)
    %update velocities

    U_new=zeros(size(U));
    [XSIZE,YSIZE,~]=size(U);
    k=dt/width;

    %solve x faces
    [X,Y]=ndgrid((1:XSIZE)-1, (1:YSIZE-1)-0.5);
    V=getV(U, X, Y, slip, solid, solidSlip);
    V_back=getV(U, X-V(:,:,1)*k, Y-V(:,:,2)*k, slip, solid, solidSlip);
    U_new(:,1:end-1,1)=V_back(:,:,1);

    %y faces
    [X,Y]=ndgrid((1:XSIZE-1)-0.5, (1:YSIZE)-1);
    V=getV(U, X, Y, slip, solid, solidSlip);
    V_back=getV(U, X-V(:,:,1)*k, Y-V(:,:,2)*k, slip, solid, solidSlip);
    U_new(1:end-1,:,2)=V_back(:,:,2);

    %enforce no velocity outside of walls
    U_new([1 end],:,1)=0;
    U_new(:,[1 end],2)=0;
end
