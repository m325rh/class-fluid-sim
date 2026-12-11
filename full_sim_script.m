%%sim setup
clear;
close all;
width=0.1;%tile  side length [m], 10 cm
xtiles=150;%cells across (columns)
ytiles=80;%cells up (rows)
rho=1.225;%kg/m^3
g=-9.81;%m/s^2, negative = down
nu=1e-5;%m^2/s
mu=rho*nu;
dt=0.01;
slip=true;%for walls, I'll deal with objects later

%ink
D=0;%want to view only velocity motion

%objects
%must be at least 2 boxes thick in all direction or itll die, and don't make it border
%a wall bc idk what will happen
solid=false(xtiles, ytiles);
solid(40:60, 37:43)=true;
solidSlip=false;

%sim params
maxIters=2000;
tol=1e-6;
nSteps=1500;
saveEvery=10;%keep every 2nd step for playback


%initial velocity and pressure
U=zeros(xtiles+1, ytiles+1, 2);
P=zeros(xtiles, ytiles);

%define pressure inlet and outlet
P_set=P;
P_set(1, :)=150;%Pa
P_set(end, :)=100;%Pa
P_override = (P_set~=0);

%Run sim


%initial velocity and pressure
U=zeros(xtiles+1, ytiles+1, 2);
P=zeros(xtiles, ytiles);

%initial ink
INK=zeros(xtiles+1, ytiles+1, 3);


%store for history
nFrames=floor(nSteps/saveEvery)+1;
hist.U=zeros([size(U) nFrames], 'single');
hist.P=zeros([size(P) nFrames], 'single');
hist.F_pressure = zeros([size(P), 2, nFrames], 'single');
hist.F_shear = zeros([size(P), 2, nFrames], 'single');
hist.t=zeros(1, nFrames);
hist.maxDiv=zeros(1, nFrames);
hist.width=width;
hist.solid=solid;
hist.solidSlip=solidSlip;
hist.INK=zeros([size(INK) nFrames], 'single');
hist.INK(:,:,:,1)=INK;
frame=1;

for step = 1:nSteps

    U = solveU(U, width, dt, slip, solid, solidSlip);
    F = zeros(size(U));
    
    %apply forcing
    %F(2,3:end-2,1)=300000;
    
    %apply viscosity and external forces
    U = U + dt*getA(F, U, width, rho, nu, slip);
    
    %solve pressure
    P = solvePressure(P, U, rho, width, dt, maxIters, solid, tol, P_set);
    %apply pressures
    U(2:end-1,1:end-1,1) = U(2:end-1,1:end-1,1) - dt/rho*(P(2:end,:)-P(1:end-1,:))/width;
    U(1:end-1,2:end-1,2) = U(1:end-1,2:end-1,2) - dt/rho*(P(:,2:end)-P(:,1:end-1))/width;
    
    %Update ink
    if(mod(step, 100)==0)
        INK(3, 13:14, 1)=1000;
    end
    INK=solveInk(INK, U, width, D, dt, slip, solid, solidSlip);
    
    %record forces
    [F_pressure, F_shear] = get_F_cell(P, U, width, solid, mu);


    %record for playback
    if mod(step, saveEvery)==0
        frame=frame+1;
        hist.U(:,:,:,frame)=U;
        hist.P(:,:,frame)=P;
        hist.INK(:,:,:,frame)=INK;
        hist.F_pressure(:,:,:,frame) = F_pressure;
        hist.F_shear(:,:,:,frame) = F_shear;
        hist.t(frame)=step*dt;
        divU=(U(2:end,1:end-1,1)-U(1:end-1,1:end-1,1)+U(1:end-1,2:end,2)-U(1:end-1,1:end-1,2))/width;
        if mean(divU(20:30, 5:20))>1
            disp("Divergance too high, terminating run")
            break;
        end
        hist.maxDiv(frame)=max(abs(divU(:)));
    end


end

%%Post processing

airflow=mean(mean(mean(hist.U(:,:,:,125:end), 4), 1), 2)
forces=sum(sum(median(hist.F_shear(:,:,:,125:end)+hist.F_pressure(:,:,:,125:end), 4), 1), 2)
addpath(fullfile(fileparts(which('sim_main')), 'visualization'))%plotting and video helpers

%videos are saved to Downloads/fluid_videos and open in your video player
videoPressureQuiver(hist)%pressure (blue = low, red = high) with velocity arrows
%videoSpeed(hist)%speed (black = still, white = fast)

%videoInk(hist, ScaleArrows=true)
videoForceQuiver(hist, 'ForceType', "pressure")
videoVelocityQuiver(hist, "ScaleArrows", true)%arrow length also grows with speed
%videoVelocityQuiver(hist, Profile=true)
%videoVelocityQuiver(hist, SpeedLimit=0.01)%set the top of the colour bar yourself

%options
%videoSpeed(hist, Player="matlab")%play in MATLAB's own player instead
%videoSpeed(hist, Upsample=1)%one grey block per cell instead of smooth
%videoPressureQuiver(hist, ScaleQuantile=1)%fit colours to the strongest frame (nothing saturates)
%renderSimulation(hist)%live playback in a figure, no video file
