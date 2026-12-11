function INK_new=solveInk(INK, U, width, D, dt, slip, solid, solidSlip)
    %dispersion
    dispRED=D*4*del2(INK(:,:,1), width, width);
    dispGREEN=D*4*del2(INK(:,:,2), width, width);
    dispBLUE=D*4*del2(INK(:,:,3), width, width);

    dispersion=cat(3,dispRED, dispGREEN, dispBLUE)*dt;

    INK_new=dispersion;

    %advection, using same back tracking method as solveU
    k=dt/width;
    [XSIZE,YSIZE,~]=size(U);

    %backtrack
    [X,Y]=ndgrid((0:XSIZE-1), (0:YSIZE-1));
    V=getV(U, X, Y, slip, solid, solidSlip);
    INK_back=getINK(INK, X-V(:,:,1)*k, Y-V(:,:,2)*k);
    INK_new=INK_new+INK_back;

end