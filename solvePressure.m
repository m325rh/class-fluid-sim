function P_new=solvePressure(P, U, p, w, dt, maxIters, solid, tol, P_set)
    
    %number of neightbors each position has
    K = [0 1 0; 1 0 1; 0 1 0];
    N = conv2(ones(size(P)).*(~solid), K, 'same');%num neighbors
    P(solid)=0;
    P_override = (P_set~=0);
    %old method
    %{
    Psum(2:end-1,:) = Psum(2:end-1,:) + P(1:end-2,:);
    Psum(1:end-1,:) = Psum(1:end-1,:) + P(2:end,:);
    
    Psum(:,2:end-1) = Psum(:,2:end-1) + P(:,1:end-2);
    Psum(:,1:end-1) = Psum(:,1:end-1) + P(:,2:end); 
    N = zeros(size(P));

    N(2:end-1,:) = N(2:end-1,:) + 1;
    N(1:end-1,:) = N(1:end-1,:) + 1;
    
    N(:,2:end-1) = N(:,2:end-1) + 1;
    N(:,1:end-1) = N(:,1:end-1) + 1;
    %}



    divU = U(1:end-1,2:end, 2)+U(2:end, 1:end-1, 1)-U(1:end-1,1:end-1,1)-U(1:end-1,1:end-1,2);
    %solve using red-black SOR
    [I, J]=size(P);
    red = mod((1:I).' + (1:J), 2) == 0;
    red = logical(red.*(~solid));
    black = ~(red|solid);
    consts=p*w*divU/dt;
    omega = 2 / (1 + sin(pi / max(size(P)))); %good for rectangles I think
    for i=1:maxIters

        %solve red first
        Psum = conv2(P, K, 'same');
        P(red)=(1-omega)*P(red)+omega*(Psum(red)-consts(red))./N(red);

        %apply fixed pressure
        P(P_override)=P_set(P_override);
        P(solid)=0;

        %then black
        Psum = conv2(P, K, 'same');
        P(black)=(1-omega)*P(black)+omega*(Psum(black)-consts(black))./N(black);


        %reapply fixed pressure
        P(P_override)=P_set(P_override);
        P(solid)=0;

        if mod(i,10)==0%termination condition
            r = conv2(P, K, 'same') - N .* P - consts;
            r(P_override)=0;
            if max(abs(r(~solid))) < tol
                break; 
            end
        end
    end
    P_new=P;
end