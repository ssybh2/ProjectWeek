function folder=Prepare_V6_Airfoils(xfoilExe,Ncrit,names,ReGrid)
% Separate, reproducible XFOIL input sets; never overwrite historical polars.
% Supply optional .dat files in Airfoil_Data using UIUC Selig coordinates.
root=fileparts(mfilename('fullpath'));
if nargin<2||isempty(Ncrit),Ncrit=9;end
if nargin<3||isempty(names),names={'NACA4412','E387','SD7037'};end
if nargin<4||isempty(ReGrid),ReGrid=[20000 30000 40000 50000 75000 100000 150000 200000 300000];end
assert(isfile(xfoilExe),'Provide the full path of xfoil.exe');
assert(isscalar(Ncrit)&&isfinite(Ncrit)&&Ncrit>0,'Invalid Ncrit');
assert(all(ReGrid>0&ReGrid==round(ReGrid)),'Invalid Reynolds grid');
[ok,attr]=fileattrib(xfoilExe);assert(ok);xfoilExe=attr.Name;
if isstring(names),names=cellstr(names);end
assert(iscell(names)&&all(cellfun(@(n)~isempty(regexp(n,'^[A-Za-z0-9_-]+$','once')),names)),'Invalid foil names');
% Check coordinates before starting.
for i=1:numel(names)
 name=names{i};
 if isempty(regexp(name,'^NACA[0-9]{4}$','once'))
  assert(isfile(fullfile(root,'Airfoil_Data',[name '.dat'])),'Missing %s.dat; obtain official coordinates first.',name);
 end
end
folder=fullfile(root,['V6_Polars_Ncrit' strrep(num2str(Ncrit),'.','p') '_' datestr(now,'yyyymmdd_HHMMSS_FFF')]);mkdir(folder);
old=pwd;guard=onCleanup(@()cd(old));cd(folder);
rows={};
for i=1:numel(names)
 name=names{i};
 if ~isempty(regexp(name,'^NACA[0-9]{4}$','once')),loadcmd=['NACA ' name(5:end)];
 else,copyfile(fullfile(root,'Airfoil_Data',[name '.dat']),folder);loadcmd=['LOAD ' name '.dat'];end
 for R=ReGrid(:)'
  stem=sprintf('%s_Re%d',name,R); d=[];
  for j=1:2
   raw=sprintf('%s_%d.raw',stem,j);inp=sprintf('%s_%d.inp',stem,j);logfile=sprintf('%s_%d.log',stem,j);
   if j==1,sweep='ASEQ 0 15 0.5';else,sweep='ASEQ 0 -8 -0.5';end
   fid=fopen(inp,'w');assert(fid>=0);
   fprintf(fid,'PLOP\nG\n\n%s\nPANE\nOPER\nVISC %d\nMACH 0\nVPAR\nN %.6g\n\nITER 400\nPACC\n%s\n\n%s\nPACC\n\nQUIT\n',loadcmd,R,Ncrit,raw,sweep);fclose(fid);
   status=system(sprintf('"%s" < "%s" > "%s" 2>&1',xfoilExe,inp,logfile));
   if status~=0,warning('XFOIL exit %d: %s',status,logfile);end
   if isfile(raw),d=[d;readFullPolar(raw)];end
  end
  if ~isempty(d),[~,ix]=unique(d(:,1));d=d(ix,:);end
  usable=size(d,1)>=8;
  if usable
   fid=fopen([stem '.txt'],'w');assert(fid>=0);
   fprintf(fid,'XFOIL V6 | %s | Re=%d | Ncrit=%.6g | Mach=0\n alpha CL CD CDp CM Top_Xtr Bot_Xtr\n ----- ----- ----- ----- ----- ----- -----\n',name,R,Ncrit);
   fprintf(fid,'%10.4f %12.6f %12.7f %12.7f %12.7f %12.7f %12.7f\n',d');fclose(fid);
  end
  gap=NaN;if size(d,1)>=2,gap=max(diff(d(:,1)));end
  rows(end+1,:)={name,R,Ncrit,size(d,1),gap,usable};
  fprintf('%s: %d converged rows; usable file: %d\n',stem,size(d,1),usable);
 end
end
writetable(cell2table(rows,'VariableNames',{'Airfoil','Re','Ncrit','Rows','MaxAlphaGap_deg','FileWritten'}),fullfile(folder,'coverage.csv'));
fprintf('XFOIL results: %s\n',folder);
end
function d=readFullPolar(file)
fid=fopen(file,'r');assert(fid>=0);guard=onCleanup(@()fclose(fid));d=zeros(0,7);started=false;
while ~feof(fid)
 s=fgetl(fid);if ~ischar(s),break;end
 if ~started,started=~isempty(regexp(s,'^\s*-{3,}\s+-{3,}','once'));continue;end
 v=sscanf(s,'%f');if numel(v)>=7&&all(isfinite(v(1:7)))&&v(3)>0,d(end+1,:)=v(1:7)';end
end
end
