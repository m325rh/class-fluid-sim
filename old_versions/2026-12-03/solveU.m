function U_new=solveU(U,width,dt)
    %conceptual goal: for each velocity, find where it would have been last
    %time step and update the current velocity with that velocity
    %I'll need to create a continuous velocity feild function function
    %use bilinear interpolation to get it, weighted average of the edge
    %vels
    
    U_new=zeros(size(U));

    %edge midpoints
    [I1,J1,~]=size(U);
    [X,Y]=ndgrid((1:I1-1)-0.5, (1:J1)-1);
    k=dt/width;

    %solve x components
    V=getV(U, X, Y);
    V_new=getV(U, X-V(:,:,2)*k, Y-V(:,:,1)*k);
    U_new(1:end-1,:,1)=V_new(:,:,1);

    %solve y components
    [X,Y]=ndgrid((1:I1)-1, (1:J1-1)-0.5);
    V=getV(U, X, Y);
    V_new=getV(U, X-V(:,:,2)*k, Y-V(:,:,1)*k);
    U_new(:,1:end-1,2)=V_new(:,:,2);

    %enforce velocities outside the field are zero
    U_new(:,[1 end],1)=0; 
    U_new([1 end],:,2)=0;
    
end

%velocity solving moved to getV