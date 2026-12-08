% Optional: run XFOIL automatically for configured airfoils and Re values.
% Install XFOIL separately and set p.xfoilExe in Design_Config.m.
clear; clc; root=fileparts(mfilename('fullpath')); addpath(root); p=Design_Config();
folder=fullfile(root,'Airfoil_Data'); if ~exist(folder,'dir'), mkdir(folder); end
exe=p.xfoilExe; if exist(exe,'file') && ~isempty(fileparts(exe)), [ok,attr]=fileattrib(exe); assert(ok); exe=attr.Name; end
old=pwd; restore=onCleanup(@()cd(old)); cd(folder);
for i=1:numel(p.airfoilNames)
    name=p.airfoilNames{i};
    if strcmp(name,'NACA4412'), loadCommand='NACA 4412';
    else
        if ~exist([name '.dat'],'file'), fprintf('Skipping %s: add %s.dat (Selig format).\n',name,name); continue; end
        loadCommand=['LOAD ' name '.dat'];
    end
    for R=p.ReGrid
        stem=sprintf('%s_Re%d',name,R); polar=[stem '.txt']; pos=[stem '_pos.tmp']; neg=[stem '_neg.tmp'];
        for direction=1:2
            if direction==1, tmp=pos; sweep='ASEQ 0 15 0.5'; else, tmp=neg; sweep='ASEQ 0 -8 -0.5'; end
            if exist(tmp,'file'), delete(tmp); end
            cmdfile=[stem '_' num2str(direction) '.inp']; logfile=[stem '_' num2str(direction) '.log'];
            fid=fopen(cmdfile,'w'); assert(fid>=0);
            fprintf(fid,'PLOP\nG\n\n%s\nPANE\nOPER\nVISC %d\nITER 200\nPACC\n%s\n\n%s\nPACC\n\nQUIT\n',loadCommand,R,tmp,sweep); fclose(fid);
            [status,msg]=system(sprintf('"%s" < "%s" > "%s" 2>&1',exe,cmdfile,logfile));
            if status~=0, warning('XFOIL status %d for %s. Inspect %s. %s',status,stem,logfile,msg); end
        end
        d=[]; if exist(pos,'file'), d=[d;Read_Xfoil_Polar(pos)]; end; if exist(neg,'file'), d=[d;Read_Xfoil_Polar(neg)]; end
        if size(d,1)<8, warning('Insufficient points for %s. Existing polar left unchanged.',stem); continue; end
        [~,ix]=unique(d(:,1)); d=d(ix,:);
        fid=fopen(polar,'w'); assert(fid>=0); fprintf(fid,'XFOIL merged sweeps | %s | Re=%d\n alpha CL CD CDp CM\n ----- ----- ----- ----- -----\n',name,R);
        fprintf(fid,'%10.4f %12.6f %12.7f 0 0\n',d'); fclose(fid);
        fprintf('%s : %d converged rows (check gaps in logs)\n',polar,size(d,1));
    end
end
fprintf('Finished XFOIL batch. Run Run_Design.m next.\n');
