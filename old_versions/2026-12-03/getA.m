function a=getA(F, U, w, rho, nu, slip)
%use MAC velocitiy placement to solve for these velocities

    arguments
    F
    U
    w
    rho = 997;    % kg/m^3
    nu = 1e-6;   % m^2/s
    slip = true;
    end

    a=zeros(size(U));
    %viscosity
    ux  = U(1:end-1,:,1);
    if slip
        uxg = [ux(1,:); ux; ux(end,:)];
    else
        uxg = [-ux(1,:); ux; -ux(end,:)];    
    end
    

    a(1:end-1,2:end-1,1) = nu*( uxg(1:end-2,2:end-1) + uxg(3:end,2:end-1) + ux(:,1:end-2) + ux(:,3:end) - 4*ux(:,2:end-1) )/w^2;
    

    uy  = U(:,1:end-1,2);
    if slip
        uyg = [uy(:,1), uy, uy(:,end)];
    else
        uyg = [-uy(:,1), uy, -uy(:,end)];
    end

    a(2:end-1,1:end-1,2) = nu*( uyg(2:end-1,1:end-2) + uyg(2:end-1,3:end) + uy(1:end-2,:) + uy(3:end,:) - 4*uy(2:end-1,:) )/w^2;


    aF=F./rho;%good to make sure I'm properly overriding velocities at borders

    a=a+aF;
end