function Extend_XFOIL_V4(dataRoot)
% Optional Re=20000 only. Existing higher-Re files are untouched.
% Requires the working XFOIL 6.99 configuration and existing airfoil .dat files.
if nargin<1 || isempty(dataRoot),dataRoot=fileparts(mfilename('fullpath'));end
addpath(dataRoot); p=Design_Config();
exe=p.xfoilExe; assert(isfile(exe),'Set p.xfoilExe to the existing XFOIL 6.99 executable.');
[ok,attr]=fileattrib(exe);assert(ok);exe=attr.Name;
folder=fullfile(dataRoot,'Airfoil_Data');assert(isfolder(folder),'Airfoil_Data missing.');
[ok,attr]=fileattrib(folder);assert(ok);folder=attr.Name;
old=pwd; cleanup=onCleanup(@()cd(old));cd(folder);
for name={'NACA4412','E387','SD7037'}
 n=name{1}; stem=[n '_Re20000']; dst=[stem '.txt'];
 if isfile(dst) && size(readLocal(dst),1)>=8
  fprintf('%s already exists; not overwritten.\n',dst);continue;
 end
 if strcmp(n,'NACA4412'), loadCmd='NACA 4412';
 else, assert(isfile([n '.dat']),'Missing %s.dat',n);loadCmd=['LOAD ' n '.dat'];end
 d=[];
 for direction=1:2
  tmp=sprintf('%s_v4_%d.tmp',stem,direction);
  inp=sprintf('%s_v4_%d.inp',stem,direction);
  log=sprintf('%s_v4_%d.log',stem,direction);
  if isfile(tmp),delete(tmp);end
  if direction==1,sweep='ASEQ 0 15 0.5';else,sweep='ASEQ 0 -8 -0.5';end
  fid=fopen(inp,'wt');assert(fid>=0);
  fprintf(fid,'PLOP\nG\n\n%s\nPANE\nOPER\nVISC 20000\nITER 300\nPACC\n%s\n\n%s\nPACC\n\nQUIT\n',loadCmd,tmp,sweep);fclose(fid);
  [status,msg]=system(sprintf('"%s" < "%s" > "%s" 2>&1',exe,inp,log));
  if status~=0,warning('XFOIL status %d: %s; see %s',status,msg,log);end
  if isfile(tmp),d=[d;readLocal(tmp)];end
 end
 if size(d,1)<8,warning('%s: insufficient points; no new polar.',n);continue;end
 [~,ix]=unique(d(:,1));d=d(ix,:);
 if size(d,1)<8,warning('%s: insufficient unique points; no new polar.',n);continue;end
 fid=fopen([dst '.new'],'wt');assert(fid>=0);
 fprintf(fid,'XFOIL merged sweeps | %s | Re=20000\n alpha CL CD CDp CM\n ----- ----- ----- ----- -----\n',n);
 fprintf(fid,'%10.4f %12.6f %12.7f 0 0\n',d');fclose(fid);
 [ok,msg]=movefile([dst '.new'],dst,'f');assert(ok,msg);
 fprintf('%s: %d rows; max alpha gap %.2f deg. Check logs; not experimental data.\n',dst,size(d,1),max(diff(d(:,1))));
end
fprintf('Re=20000 attempt finished. V4 automatically loads available polars.\n');
end
function d=readLocal(file)
fid=fopen(file,'r');assert(fid>=0);guard=onCleanup(@()fclose(fid));d=zeros(0,3);started=false;
while ~feof(fid)
 s=fgetl(fid);if ~ischar(s),break;end
 if ~started,started=~isempty(regexp(s,'^\s*-{3,}\s+-{3,}','once'));continue;end
 v=sscanf(s,'%f');if numel(v)>=5&&all(isfinite(v(1:3)))&&v(3)>0,d(end+1,:)=v(1:3)';end
end
if ~isempty(d),[~,ix]=unique(d(:,1));d=d(ix,:);end
end
