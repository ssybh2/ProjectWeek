% Place beside Design_Config.m. Existing Airfoil_Data and Results are untouched.
clear; clc; close all;
root=fileparts(mfilename('fullpath')); addpath(root);
p=Design_Config(); p.useSurrogate=false;
% Optional 20k polars are automatically used if present; no XFOIL rerun needed.
p.ReGrid=unique([20000 p.ReGrid]);
p.v3Seeds=3;              % number of best blade/airfoil seeds refined
p.v3ChordSteps=[4 2];     % independent chord offsets in mm, 2 passes
p.v3TwistSteps=[2 1];     % independent twist offsets in deg, 2 passes
p.v3Voltages=[9.9 10.5 11.1 11.7 12.6]; % loaded voltage hypotheses
out=fullfile(root,['Results_V3_' datestr(now,'yyyymmdd_HHMMSS_FFF')]); mkdir(out);
fprintf('V3: %.0f g, %.0f mm, %.3f N hover / %.3f N peak per duct\n',p.mass*1000,p.D*1000,p.T_hover,p.T_peak);
Propeller_Design_V3(p,root,out);
archive=[out '.zip']; [~,folderName]=fileparts(out);
zip(archive,{folderName,'Airfoil_Data','Run_Design_V3.m','Propeller_Design_V3.m','Design_Config.m','Read_Xfoil_Polar.m'},root);
fprintf('Export ZIP: %s\n',archive);
