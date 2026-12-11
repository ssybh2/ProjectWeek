function folder=Prepare_V71_Airfoils(xfoilExe,Ncrit)
% Generate a consistent SD7037 polar library, including low Re.
% No fabricated polar points or fallback extrapolation.
if nargin<2||isempty(Ncrit), Ncrit=9; end
ReGrid=[10000 12500 15000 17500 20000 25000 30000 40000 50000 75000 100000 150000 200000 300000];
folder=Prepare_V6_Airfoils(xfoilExe,Ncrit,{'SD7037'},ReGrid);
t=readtable(fullfile(folder,'coverage.csv'));
disp(t);
ok=t.FileWritten~=0;
if ~any(ok), error('No usable polar files. Inspect XFOIL logs in %s',folder);end
if ~all(ok), warning('Some Re sweeps failed. Inspect coverage.csv and raw logs.');end
if ~any(ok & t.Re<20000), warning('No usable sub-20k polar file; low-Re extension did not succeed.');end
fprintf('Usable polar file Re range: %d to %d (not full alpha coverage)\n',min(t.Re(ok)),max(t.Re(ok)));
fprintf('Run_Design_V71(''quick'',pwd,0.857,227,folder)\n');
end
