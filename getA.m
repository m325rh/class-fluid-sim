function a=getA(F, U, w, rho, nu, slip)
    %solve acceleration due to viscocity and external forces
    
    arguments
    F
    U
    w
    rho = 997;    % kg/m^3
    nu = 1e-6;   % m^2/s
    slip = true;
    end

    a=zeros(size(U));


    %solve x faces

    ux  = U(:,1:end-1,1);

    %slip condition
    if slip
        uxg = [ux(:,1), ux, ux(:,end)];
    else
        uxg = [-ux(:,1), ux, -ux(:,end)];
    end
    %apply
    a(2:end-1,1:end-1,1) = nu*( uxg(2:end-1,1:end-2) + uxg(2:end-1,3:end) + ux(1:end-2,:) + ux(3:end,:) - 4*ux(2:end-1,:) )/w^2;

    %y faces
    uy  = U(1:end-1,:,2);
    if slip
        uyg = [uy(1,:); uy; uy(end,:)];
    else
        uyg = [-uy(1,:); uy; -uy(end,:)];
    end

    a(1:end-1,2:end-1,2) = nu*( uyg(1:end-2,2:end-1) + uyg(3:end,2:end-1) + uy(:,1:end-2) + uy(:,3:end) - 4*uy(:,2:end-1) )/w^2;

    %external forces on applicable faces
    free = false(size(U));
    free(2:end-1,1:end-1,1) = true;
    free(1:end-1,2:end-1,2) = true;
    aF=(F./rho).*free;

    a=a+aF;
end
