function p = Design_Config()
% Edit this file, then run Run_Design.m. SI units unless indicated.
p.mass=2.0; p.g=9.80665; p.rotors=2; p.D=0.230; p.R=p.D/2;
p.rh=0.020; p.rho=1.225; p.mu=1.81e-5; p.TWR=1.25;
p.T_hover=p.mass*p.g/p.rotors; p.T_peak=p.TWR*p.T_hover;
p.KV=980; p.Rm=0.123; p.I0=0.7; p.Kt=60/(2*pi*p.KV);
p.V=11.1; p.etaESC=0.96; p.capacity_Ah=2.2;
p.I_cont=10; % provisional screening threshold ONLY; not a thermal rating
p.I_short=20; % datasheet 30 s; NOT a continuous rating
p.kD=1.25; % ASSUMED total/rotor thrust ratio; not measured
p.kSensitivity=[1 1.25 1.5 2]; % 1=open; 2=ideal cylindrical duct
p.blades=[2 3 4]; p.chordScale=[0.75 1 1.25];
p.designRPM=[7000 8500 9500]; p.alphaDesign=[3 5 7];
p.sections=32; p.rpmMax=p.KV*p.V; p.rpmMin=1000;
p.airfoilNames={'NACA4412','E387','SD7037'};
p.ReGrid=[30000 50000 100000 150000 200000 300000];
p.useSurrogate=false; % permits explicitly labelled synthetic NACA4412 only
p.xfoilExe='xfoil'; % Set the installed XFOIL path before regenerating polars.
p.savePlots=true;
end
