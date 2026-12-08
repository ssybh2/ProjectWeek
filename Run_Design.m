% One-click entry point: open this script in MATLAB and press Run.
clear; clc; close all;
root=fileparts(mfilename('fullpath')); addpath(root);
p=Design_Config(); out=fullfile(root,'Results'); if ~exist(out,'dir'), mkdir(out); end
fprintf('Twin duct: %.0f g, D=%.0f mm, hover %.3f N, peak %.3f N per duct\n',p.mass*1000,p.D*1000,p.T_hover,p.T_peak);
fprintf('Assumed duct ratio %.2f; provisional current screen %.1f A\n',p.kD,p.I_cont);
Propeller_Design(p,root,out);
