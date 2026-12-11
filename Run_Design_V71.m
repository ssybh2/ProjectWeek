function result = Run_Design_V71(mode,dataRoot,designMass,diameterMM,polarFolder,airfoilNames)
% V7.1: smooth single-airfoil 2/3/4-blade BEMT screening.
% One airfoil per blade, no spanwise mixing. Numerical predictions only.
% Example: Run_Design_V71('quick',pwd,.857,227)
root=fileparts(mfilename('fullpath'));
if nargin<1 || isempty(mode), mode='quick'; end
if nargin<2 || isempty(dataRoot), dataRoot=root; end
if nargin<3 || isempty(designMass), designMass=.857; end
if nargin<4 || isempty(diameterMM), diameterMM=227; end
if nargin<5 || isempty(polarFolder), polarFolder=fullfile(dataRoot,'Airfoil_Data'); end
if nargin<6 || isempty(airfoilNames), airfoilNames={'SD7037'}; end
if ischar(airfoilNames)||isstring(airfoilNames), airfoilNames=cellstr(airfoilNames); end
assert(any(strcmpi(mode,{'quick','full'})),'Use quick or full.');
assert(isscalar(designMass)&&isfinite(designMass)&&designMass>0,'Mass must be kg.');
assert(isscalar(diameterMM)&&isfinite(diameterMM)&&diameterMM>40&&diameterMM<230,'Diameter must be mm, strictly below 230.');
p=struct('mass',2,'g',9.80665,'rotors',2,'D',.230,'R',.115,'rh',.020,...
 'rho',1.225,'mu',1.81e-5,'TWR',1.25,'KV',980,'Rm',.123,'I0',.7,...
 'etaESC',.96,'V',11.1,'I_cont',10,'I_short',20,'kD',1.25,'capacity_Ah',2.2);
cfg=fullfile(dataRoot,'Design_Config.m');
if isfile(cfg)
 addpath(dataRoot); q=Design_Config();
 names=fieldnames(p);
 for j=1:numel(names), if isfield(q,names{j}), p.(names{j})=q.(names{j}); end, end
end
p.mass=designMass; p.D=diameterMM/1000; p.hoverSec=120; p.usableFraction=.80; p.auxW=5; % provisional total auxiliary power
p.R=p.D/2; p.Kt=60/(2*pi*p.KV); p.T_hover=p.mass*p.g/p.rotors;
p.T_peak=p.T_hover*p.TWR; p.volts=unique([9.9 10.5 p.V 11.7 12.6]);
p.lowV=10.5; p.kn=linspace(p.rh,p.R,6);
assert(p.rh>0 && p.rh<p.R && p.kD>=1 && p.kD<=2 && p.I_cont>0 && p.I_short>=p.I_cont);

base=loadPolars(polarFolder);
base=base(ismember({base.name},airfoilNames));
assert(all(ismember(airfoilNames,{base.name})),'Requested airfoil missing usable polar data.');
for j=1:numel(base), fprintf('%s polar Re range %d to %d (%d grids)\n',base(j).name,min(base(j).Re),max(base(j).Re),numel(base(j).Re)); end
assert(~isempty(base),'No usable XFOIL polar sets found.');
assert(numel(base)<=6,'Limit screening to six airfoils; use a smaller polar folder.');
out=fullfile(dataRoot,['Results_V71_' datestr(now,'yyyymmdd_HHMMSS_FFF')]); mkdir(out);
save(fullfile(out,'configuration.mat'),'p','base','mode','polarFolder');
fprintf('V7.1 %s | %.0f g | %.1f mm | %s\n',mode,p.mass*1000,p.D*1000,polarFolder);
% Independently optimize each blade count.
result=table();
for B=[4 2 3]
 group=fullfile(out,sprintf('B%d_single',B)); mkdir(group);
 row=runGroup(p,base,B,mode,group,dataRoot,polarFolder);
 if isempty(result), result=row; else, result=[result;row]; end
 writetable(result,fullfile(out,'comparison.csv'));
end
result=sortrows(result,'Blades');
writetable(result,fullfile(out,'comparison.csv'));
disp(result);
try
 compareControls(p,out);
catch e, warning('Fixed-geometry controls: %s',e.message); end
try
 f=figure('Color','w','Name','V7.1 matched-thrust power');
 val=NaN(3,1); for j=1:height(result), if result.RobustPass(j)&&result.MeshOK(j)&&result.SampledEnvelopePass(j), val(result.Blades(j)-1)=result.LowHover_W(j);end,end
 bar(2:4,val); xlabel('Blade count'); ylabel('10.5 V hover input power [W]'); grid on; saveas(f,fullfile(out,'comparison_power.png'));
catch e, warning('Comparison plot: %s',e.message); end
fprintf('V7.1 results: %s\n',out);
end

function row=runGroup(p,polarLibrary,B,mode,out,dataRoot,polarFolder)
rng(2004,'twister');
pol=polarLibrary; np=numel(pol);
if strcmpi(mode,'quick'), nSeed=24; nChild=12; nGen=1; nFinal=8; n128=4; nRPM=75;
else, nSeed=72; nChild=24; nGen=4; nFinal=16; n128=8; nRPM=120; end
fprintf('B%d single: %d airfoils, %d seeds/airfoil\n',B,np,nSeed);
rpm=linspace(2000,max(p.volts)*p.KV,nRPM);
G={}; F=[]; stage={}; M=[]; O=[]; Gap=[];
scale=(2/B)^.55;
% Same trial budget and normalized seed draws, but do not force root
% chord to shrink with B. The upper root limit follows the solidity bound.
rootMin=.020; rootMax=min(.035,.89*2*pi*p.rh/B);
assert(rootMax>rootMin,'Root radius too small for current chord search; review p.rh.');
U=rand(nSeed,6);
U(1,:)=[.55 .55 .65 .40 .50 .50];
U(2,:)=[.80 .75 .80 .35 .30 .55];
U(3,:)=[.35 .40 .40 .60 .65 .35];
for f=1:np
 for j=1:nSeed
  v=U(j,:);
  cr=rootMin+(rootMax-rootMin)*v(1);
  cm=max(cr+.0015,scale*(.035+.015*v(2)));
  ct=min(cm-.001,scale*(.014+.016*v(3)));
  g=makeGeom(B,cr,cm,ct,.20+.30*v(4),4200+4500*v(5),1.5+5*v(6));
  % Four-blade root-biased templates within the same search budget.
  % Include the previous V7 reference shape and a wider-root alternative.
  if B==4 && j==1, g=makeGeom(B,.023038,.024248,.013585,.428062,6057.326058,2.039606);end
  if B==4 && j==2, g=makeGeom(B,min(.027,rootMax),.032,.019,.35,6000,3);end
  if B==4 && j==3, g=makeGeom(B,min(.025,rootMax),.030,.018,.38,6500,3.5);end
  if B==2 && j==1, g=makeGeom(B,.0288,.041,.0212,.318,5550,4.25);end
  if B==3 && j==1, g=makeGeom(B,.026988,.028405,.015914,.428062,6057.326058,2.039606);end
  add(g,f,'template');
 end
end
for gen=1:nGen
 for f=1:np
  ix=find(F==f); if isempty(ix), continue; end
  [~,ord]=sort(score(M(ix,:),p)+Gap(ix)); pool=ix(ord(1:min(5,numel(ord))));
  for j=1:nChild
   g=G{pool(randi(numel(pool)))};
   q=1/(1+.4*(gen-1));
   g.cRoot=min(rootMax,max(rootMin,g.cRoot+.0025*q*randn));
   g.cMax=min(.045,max(g.cRoot+.001,g.cMax+scale*.003*q*randn));
   g.cTip=min(g.cMax-.0005,max(.005,g.cTip+scale*.002*q*randn));
   g.peakFrac=g.peakFrac+.04*q*randn;
   g.n=g.n+450*q*randn; g.a=g.a+.65*q*randn;
   add(g,f,sprintf('generation_%d',gen));
  end
 end
 fprintf('B%d generation %d: %d evaluated\n',B,gen,size(M,1));
end
assert(~isempty(G),'No valid geometry candidates for B%d',B);
names={'NomCont_N','NomShort_N','LowCont_N','LowShort_N','Hover_W','Hover_A','HoverRPM','HoverFound','ValidSamples','NomMass_kg','LowMass_kg','LowHover_W','LowHoverBus_A','LowHoverRPM','LowHoverFound','MissionUsed_mAh','NomMissionUsed_mAh'};
tab=array2table(M,'VariableNames',names);
tab.ID=(1:height(tab))'; tab.Airfoil=arrayfun(@(f)pol(f).name,F,'UniformOutput',false);
tab.Blades=reshape(cellfun(@(g)g.B,G),[],1); tab.Stage=stage;
tab.Pareto=false(height(tab),1); tab.Pareto(pareto(O))=true;
tab.HoverGap=Gap; tab.Score=score(M,p)+Gap;
tab.NominalPass=tab.NomMass_kg>=p.mass & tab.HoverFound>0;
tab.LowVoltagePass=tab.LowMass_kg>=p.mass & tab.LowHoverFound>0;
tab.RobustPass=tab.NominalPass & tab.LowVoltagePass;
tab=sortrows(tab,{'RobustPass','NominalPass','Score'},{'descend','descend','ascend'});
writetable(tab,fullfile(out,'candidate_rankings.csv'));
writetable(tab(tab.Pareto,:),fullfile(out,'pareto_front.csv'));
save(fullfile(out,'search_state.mat'),'G','F','M','p','stage','pol');
% Re-evaluate finalists on dense RPM grids and 64 sections. No interpolation
% across invalid samples. Coarse search passes are never final passes.
ids=[];
for f=1:np
 ix=find(strcmp(tab.Airfoil,pol(f).name));
 ids=[ids;tab.ID(ix(1:min(nFinal,numel(ix))))]; %#ok<AGROW>
end
ids=unique(ids,'stable');
dense=unique([linspace(2000,max(p.volts)*p.KV,241),rpm]);
MF=[]; GF=[]; maps=cell(numel(ids),1);
for j=1:numel(ids)
 [MF(j,:),maps{j}]=evaluate(p,G{ids(j)},pol(F(ids(j))),dense,64,p.kD);
 GF(j,1)=hoverGap(p,maps{j});
end
ft=array2table(MF,'VariableNames',names); ft.ID=ids; ft.Airfoil=tab.Airfoil(arrayfun(@(id)find(tab.ID==id,1),ids)); ft.Blades=repmat(B,height(ft),1);
ft.NominalPass=ft.NomMass_kg>=p.mass & ft.HoverFound>0;
ft.LowVoltagePass=ft.LowMass_kg>=p.mass & ft.LowHoverFound>0; ft.RobustPass=ft.NominalPass&ft.LowVoltagePass;
ft.HoverGap=GF; ft.Score=score(MF,p)+GF; ft=sortrows(ft,{'RobustPass','NominalPass','Score'},{'descend','descend','ascend'});
writetable(ft,fullfile(out,'finalists_64.csv'));
% Check up to three leading finalists at 128 stations. The final selection
% is based on these results; compare 32/64/128 independently.
ids128=[];
for f=1:np
 ix=find(strcmp(ft.Airfoil,pol(f).name));
 ids128=[ids128;ft.ID(ix(1:min(n128,numel(ix))))]; %#ok<AGROW>
end
ids128=unique(ids128,'stable'); H=[]; GH=[]; maps128=cell(numel(ids128),1);
for j=1:numel(ids128)
 [H(j,:),maps128{j}]=evaluate(p,G{ids128(j)},pol(F(ids128(j))),dense,128,p.kD);
 GH(j,1)=hoverGap(p,maps128{j});
end
ht=array2table(H,'VariableNames',names); ht.ID=ids128; ht.Airfoil=tab.Airfoil(arrayfun(@(id)find(tab.ID==id,1),ids128)); ht.Blades=repmat(B,height(ht),1);
ht.NominalPass=ht.NomMass_kg>=p.mass & ht.HoverFound>0;
ht.LowVoltagePass=ht.LowMass_kg>=p.mass & ht.LowHoverFound>0; ht.RobustPass=ht.NominalPass&ht.LowVoltagePass;
ht.HoverGap=GH; ht.Score=score(H,p)+GH; ht=sortrows(ht,{'RobustPass','NominalPass','Score'},{'descend','descend','ascend'});
writetable(ht,fullfile(out,'finalists_128.csv'));
id=ht.ID(1); g=G{id}; foil=pol(F(id)); z=maps128{find(ids128==id,1)};
[~,z32]=evaluate(p,g,foil,dense,32,p.kD);
[~,z64]=evaluate(p,g,foil,dense,64,p.kD);
mesh=[]; for n=[32 64 128]
 if n==32, zz=z32; elseif n==64, zz=z64; else, zz=z; end
 [m,~]=metrics(p,zz);
 mesh(end+1,:)=[n,m]; %#ok<AGROW>
end
mt=array2table(mesh,'VariableNames',[{'Sections'},names]); writetable(mt,fullfile(out,'mesh_convergence.csv'));
% Strict flag for a mesh-sensitive result, not a guarantee of convergence.
meshOK=all(isfinite(mesh(2:3,2:5)),'all') && all(abs(mesh(3,2:5)-mesh(2,2:5))./max(abs(mesh(3,2:5)),.01)<.03) && all(mesh(3,2:5)>0);
[~,vtab]=metrics(p,z); writetable(vtab,fullfile(out,'voltage_mass_sensitivity.csv'));
writeMap(p,z,fullfile(out,'performance_map.csv'));
dm=[]; for k=[1 1.25 1.5 2]
 [m,~]=evaluate(p,g,foil,dense,64,k); dm(end+1,:)=[k,m]; %#ok<AGROW>
end
writetable(array2table(dm,'VariableNames',[{'DuctRatio'},names]),fullfile(out,'duct_sensitivity.csv'));
r=linspace(p.rh,p.R,81); [c,b]=geometry(p,g,r); [kc,kb]=geometry(p,g,p.kn);
writetable(table(r(:)*1000,c(:)*1000,b(:),'VariableNames',{'Radius_mm','Chord_mm','BladeAngle_deg'}),fullfile(out,'blade_geometry.csv'));
writetable(table(p.kn(:)*1000,kc(:)*1000,kb(:),'VariableNames',{'Radius_mm','Chord_mm','BladeAngle_deg'}),fullfile(out,'control_points.csv'));
writetable(struct2table(g),fullfile(out,'design_parameters.csv'));
[envelopeMM,cadOK]=exportCAD(dataRoot,polarFolder,out,foil,p,g);
coverage={}; for f=1:numel(polarLibrary), for j=1:numel(polarLibrary(f).Re)
 d=polarLibrary(f).d{j}; coverage(end+1,:)={polarLibrary(f).name,polarLibrary(f).Re(j),size(d,1),min(d(:,1)),max(d(:,1)),max(diff(d(:,1)))}; %#ok<AGROW>
end,end
writetable(cell2table(coverage,'VariableNames',{'Airfoil','Re','Rows','AlphaMin','AlphaMax','MaxAlphaGap'}),fullfile(out,'polar_coverage.csv'));
status='NO VERIFIED NUMERICAL PASS AMONG REFINED CANDIDATES';
if ht.RobustPass(1), meshOK=meshOK && all(isfinite(mesh(2:3,[6 13])),'all') && all(abs(mesh(3,[6 13])-mesh(2,[6 13]))./max(abs(mesh(3,[6 13])),.01)<.03); end
if ht.RobustPass(1) && meshOK, status='ROBUST NUMERICAL SCREEN PASS ONLY'; elseif ht.NominalPass(1) && meshOK, status='NOMINAL SCREEN PASS ONLY'; end
fid=fopen(fullfile(out,'summary.txt'),'w'); assert(fid>=0);
fprintf(fid,'%s\nCandidate %d: %s, %d blades\nEvaluated %d, refined %d at 64, %d at 128 sections\n',status,id,foil.name,g.B,height(tab),height(ft),height(ht));
fprintf(fid,'Nominal combined mass %.3f kg; low-voltage combined mass %.3f kg at %.2f V\n',ht.NomMass_kg(1),ht.LowMass_kg(1),p.lowV);
fprintf(fid,'Nominal continuous/short sampled thrust %.3f / %.3f N\n',ht.NomCont_N(1),ht.NomShort_N(1));
fprintf(fid,'Design mass %.3f kg, 120 s mission; target per duct %.4f N, peak %.4f N\n',p.mass,p.T_hover,p.T_peak);
fprintf(fid,'Nominal hover power %.3f W at %.0f RPM; near-target continuous hover found %d\n',ht.Hover_W(1),ht.HoverRPM(1),ht.HoverFound(1));
fprintf(fid,'Low voltage hover %.3f W per motor at %.0f RPM, %.3f A bus per motor\n',ht.LowHover_W(1),ht.LowHoverRPM(1),ht.LowHoverBus_A(1));
fprintf(fid,'120 s battery consumption %.1f mAh at %.2f V, %.1f mAh usable, total auxiliary %.1f W (assumed)\n',ht.MissionUsed_mAh(1),p.lowV,1000*p.capacity_Ah*p.usableFraction,p.auxW);
fprintf(fid,'Mission capacity estimate assumes fixed loaded voltage; not thermal or discharge validation.\n');
fprintf(fid,'64/128 envelope difference <3%% for all four thrust metrics: %d\n',meshOK);
fprintf(fid,'Zero envelope thrust means no valid positive sample; not physical zero thrust. NaN hover means no validated near-target continuous operating point was found.\n');
fprintf(fid,'Stochastic finite search; no global guarantee. Sample maxima are not certified limits. kD %.2f and %.1f A continuous threshold unvalidated. No thermal or structural validation.\n',p.kD,p.I_cont);
fclose(fid);
try
 f=figure('Color','w','Name','V7.1 Pareto'); scatter(tab.NomMass_kg,tab.LowMass_kg,18,tab.Score,'filled'); hold on;
 scatter(tab.NomMass_kg(tab.Pareto),tab.LowMass_kg(tab.Pareto),50,'k'); grid on; xlabel('Nominal combined mass [kg]'); ylabel('10.5 V combined mass [kg]'); colorbar; saveas(f,fullfile(out,'pareto.png'));
 f=figure('Color','w','Name','V7.1 geometry'); subplot(2,1,1); plot(r*1000,c*1000,'-',p.kn*1000,kc*1000,'o'); ylabel('Chord [mm]'); grid on; subplot(2,1,2); plot(r*1000,b,'-',p.kn*1000,kb,'o'); xlabel('Radius [mm]'); ylabel('Blade angle [deg]'); grid on; saveas(f,fullfile(out,'geometry.png'));
 f=figure('Color','w','Name','V7.1 reachable envelope'); y=z.T; y(~z.valid)=NaN; [co,sh]=screens(p,z,p.V); a=y; a(~co)=NaN; d=y; d(~sh)=NaN;
 plot(z.rpm,y,'--','DisplayName','Aerodynamic only'); hold on; plot(z.rpm,d,'.-','DisplayName','Short screen'); plot(z.rpm,a,'.-','DisplayName','Continuous screen'); yline(p.T_hover,':','Hover'); yline(p.T_peak,':','Peak'); grid on; xlabel('RPM'); ylabel('Single duct thrust [N]'); legend('Location','best'); saveas(f,fullfile(out,'performance.png'));
 f=figure('Color','w','Name','V7.1 voltage mass'); plot(vtab.Voltage_V,vtab.CombinedMass_kg,'o-',vtab.Voltage_V,vtab.ShortLiftMass_kg,'s-'); grid on; xlabel('Loaded voltage [V]'); ylabel('Mass [kg]'); legend('Combined screen','Short lift only'); saveas(f,fullfile(out,'voltage_mass.png'));
catch e, warning('Plot export: %s',e.message); end
type(fullfile(out,'summary.txt'));
% Matched-thrust radial output, not per-section extrapolation.
if ht.LowHoverFound(1)
 [~,local]=solveMap(p,g,foil,ht.LowHoverRPM(1),128,p.kD);
 writetable(local,fullfile(out,'hover_sections.csv'));
end
% Always export diagnostics, even when no valid hover exists.
near=find(isfinite(z.T)&isfinite(z.rpm));
if ~isempty(near)
 [~,ord]=sort(abs(z.T(near)-p.T_hover)); near=near(ord(1:min(5,numel(ord))));
 [co,~]=screens(p,z,p.lowV);
 diag=table(z.rpm(near),z.T(near),z.Pe(near),z.valid(near),co(near),z.ReBad(near),z.PolarBad(near),z.SolverBad(near),z.ForceBad(near),'VariableNames',{'RPM','DiagnosticThrust_N','DiagnosticElectrical_W','ModelValid','LowVoltageContinuous','ReBad','PolarGapBad','SolverBad','ForceBad'});
 writetable(diag,fullfile(out,'near_hover_diagnostics.csv'));
 for jj=1:numel(near)
  [~,local]=solveMap(p,g,foil,z.rpm(near(jj)),128,p.kD);
  writetable(local,fullfile(out,sprintf('near_hover_sections_%02d.csv',jj)));
 end
end
row=ht(1,:); row.Strategy={'single'}; row.MeshOK=meshOK;
row.CADExportOK=cadOK; row.SampledEnvelope_mm=envelopeMM; row.SampledEnvelopePass=cadOK&&envelopeMM<230;
row.ValidCandidates=height(tab); row.AttemptedTemplates=np*nSeed;
row.MixedPolarProxy=false;
fprintf('Group results: %s\n',out);
 function add(candidate,fi,label)
  if ~geomOK(p,candidate), return; end
  [cm,map0]=evaluate(p,candidate,pol(fi),rpm,32,p.kD);
  G{end+1}=candidate; F(end+1,1)=fi; stage{end+1,1}=label;
  M(end+1,:)=cm; Gap(end+1,1)=hoverGap(p,map0); hp=cm(12); if ~isfinite(hp), hp=1e4; end
  O(end+1,:)=[hp,-cm(10),-cm(11),-cm(4)];
 end
end

function g=makeGeom(B,cRoot,cMax,cTip,peakFrac,n,a)
g=struct('B',B,'cRoot',cRoot,'cMax',cMax,'cTip',cTip,'peakFrac',peakFrac,'n',n,'a',a);
end
function [c,b]=geometry(p,g,r)
% Single chord maximum and C2 continuity; no independent point perturbations.
x=(r-p.rh)/(p.R-p.rh);
u=max(0,min(1,x/g.peakFrac));
v=max(0,min(1,(x-g.peakFrac)/(1-g.peakFrac)));
h=@(t) t.^3.*(10-15*t+6*t.^2);
c=g.cRoot+(g.cMax-g.cRoot)*h(u)-(g.cMax-g.cTip)*h(v);
% Physical twist template: actual incidence is solved in BEMT.
vi=sqrt(p.kD*p.T_hover/(2*p.rho*pi*(p.R^2-p.rh^2)));
b=atan2d(vi,g.n*2*pi/60*r)+g.a;
end
function yes=geomOK(p,g)
if ~(g.cRoot>=.005&&g.cTip>=.005&&g.cMax>=max(g.cRoot,g.cTip)&&g.cMax<=.045 ...
    &&g.peakFrac>=.18&&g.peakFrac<=.58&&g.n>=3500&&g.n<=11000&&g.a>=0&&g.a<=9)
 yes=false;return
end
r=linspace(p.rh,p.R,401); [c,b]=geometry(p,g,r);
[~,pk]=max(c);
yes=all(isfinite(c)&isfinite(b)&c>=.005&c<=.045&b>=3&b<=48&g.B*c./(2*pi*r)<=.90) ...
 && all(diff(c(1:pk))>=-1e-9)&&all(diff(c(pk:end))<=1e-9) ...
 && all(diff(b)<=1e-8)&&all(abs(diff(c)./diff(r))<=1.8)&&all(abs(diff(b)./diff(r))<=2500);
end
function ids=pareto(O)
n=size(O,1); keep=true(n,1);
for i=1:n, keep(i)=~any(all(O<=O(i,:),2)&any(O<O(i,:),2)); end
ids=find(keep);
end
function s=score(M,p)
hp=M(:,12); hp(~isfinite(hp))=1e4;
% Above-target mass margin is not rewarded in mission ranking.
s=10*(M(:,8)==0)+10*(M(:,15)==0)+4*max(0,1-M(:,10)/p.mass)+4*max(0,1-M(:,11)/p.mass)+max(0,1-M(:,4)/p.T_peak)+hp/100;
end
function gap=hoverGap(p,z)
% Non-pass ranking only: favour proximity to target among valid low-V points.
[co,~]=screens(p,z,p.lowV);
if any(co), gap=min(2,min(abs(z.T(co)-p.T_hover))/p.T_hover);
else, gap=2; end
if any(co&z.T>=p.T_hover&z.T<=1.003*p.T_hover),gap=0;end
end
function [m,z]=evaluate(p,g,pol,rpm,n,k)
z=solveMap(p,g,pol,rpm,n,k);
% Locate near-target intervals using diagnostic thrust, then recompute
% actual points. Invalid predictions are used ONLY to choose probe RPMs.
% Never mark an invalid point as a valid operating point or interpolate a pass.
if n>=64
 cross=find(isfinite(z.T(1:end-1))&isfinite(z.T(2:end)) & ...
  (z.T(1:end-1)-p.T_hover).*(z.T(2:end)-p.T_hover)<=0);
 probe=[];
 for jj=cross(:)'
  probe=[probe,linspace(z.rpm(jj),z.rpm(jj+1),17)]; %#ok<AGROW>
 end
 if ~isempty(probe), z=appendMap(z,solveMap(p,g,pol,unique(probe),n,k)); end
end
% Refine target between adjacent valid continuous samples; reject invalid gap.
[co,~]=screens(p,z,p.V); [coLow,~]=screens(p,z,p.lowV);
for mask={coLow,co}
 good=mask{1}; j=find(good(1:end-1)&good(2:end)&z.T(1:end-1)<=p.T_hover&z.T(2:end)>=p.T_hover,1);
 if isempty(j), continue; end
 a=z.rpm(j); b=z.rpm(j+1); best=solveMap(p,g,pol,b,n,k); valid=true;
 for it=1:12
  mid=solveMap(p,g,pol,(a+b)/2,n,k);
  if ~mid.valid, valid=false; break; end
  if mid.T>=p.T_hover, b=mid.rpm; best=mid; else, a=mid.rpm; end
  if best.T>=p.T_hover && best.T<=1.001*p.T_hover, break; end
 end
 if valid && best.valid && best.T>=p.T_hover && best.T<=1.003*p.T_hover
  extra=best; break;
 end
end
if exist('extra','var'), z=appendMap(z,extra); end
[m,~]=metrics(p,z);
end
function z=appendMap(z,extra)
fn=fieldnames(z);
for ii=1:numel(fn), z.(fn{ii})=[z.(fn{ii});extra.(fn{ii})];end
[~,ord]=unique(z.rpm,'sorted');
for ii=1:numel(fn), vv=z.(fn{ii});z.(fn{ii})=vv(ord);end
end
function [z,local]=solveMap(p,g,pol,rpm,n,k)
% Vectorized annular inflow solve for all RPMs. Same simplified duct
% momentum and swirl approximation as V3; invalid final polar points rejected.
rpm=rpm(:); dr=(p.R-p.rh)/n; r=p.rh+((1:n)-.5)*dr; [c,b]=geometry(p,g,r);
U=rpm*2*pi/60*r; R=repmat(r,numel(rpm),1); C=repmat(c,numel(rpm),1); B=repmat(b,numel(rpm),1);
lo=.05+zeros(size(U)); hi=75+zeros(size(U));
fl=residual(lo,p,g,pol,k,R,C,B,U); fh=residual(hi,p,g,pol,k,R,C,B,U);
bracket=fl>=0&fh<=0;
for i=1:22
 phi=(lo+hi)/2; f=residual(phi,p,g,pol,k,R,C,B,U);
 mask=f>0; lo(mask)=phi(mask); hi(~mask)=phi(~mask);
end
phi=(lo+hi)/2; [f,cl,cd,Re,W,ok,Ct]=residual(phi,p,g,pol,k,R,C,B,U);
Cn=cl.*cosd(phi)-cd.*sind(phi);
dT=.5*p.rho*g.B*W.^2.*C.*Cn*dr; dQ=.5*p.rho*g.B*W.^2.*C.*Ct.*R*dr;
Tr=sum(dT,2); Q=sum(dQ,2); Im=max(0,Q/p.Kt+p.I0); Vm=rpm/p.KV+p.Rm*Im; Pe=Vm.*Im/p.etaESC;
reOK=Re>=min(pol.Re)&Re<=max(pol.Re); solveOK=bracket&abs(f)<1e-4; forceOK=Cn>0&Ct>=0;
valid=all(ok&solveOK&forceOK,2)&isfinite(Pe)&Q>0;
z=struct('rpm',rpm,'T',k*Tr,'Tr',Tr,'Q',Q,'Im',Im,'Vm',Vm,'Pe',Pe,'valid',valid,...
 'ReBad',sum(~reOK,2),'PolarBad',sum(~ok&reOK,2),'SolverBad',sum(~solveOK,2),'ForceBad',sum(~forceOK,2));
if nargout>1
 assert(numel(rpm)==1,'Radial output requires one RPM');
 local=table(r(:)*1000,c(:)*1000,b(:),Re(:),phi(:),reshape(B-phi,[],1),cl(:),cd(:),dT(:),dQ(:),reOK(:),reshape(Re<min(pol.Re),[],1),reshape(Re>max(pol.Re),[],1),reshape(ok&reOK,[],1),solveOK(:),forceOK(:),reshape(ok&solveOK&forceOK,[],1), 'VariableNames',{'Radius_mm','Chord_mm','Twist_deg','Re','Inflow_deg','Alpha_deg','CL','CD','Rotor_dT_N','dQ_Nm','ReInRange','ReBelowMin','ReAboveMax','PolarValid','SolverValid','ForceValid','Valid'});
end
end
function [f,cl,cd,Re,W,ok,Ct]=residual(phi,p,g,pol,k,r,c,b,U)
s=sind(phi); co=cosd(phi); a=b-phi; W=U./max(co,.1);
for j=1:5
 Re=p.rho*W.*c/p.mu; [cl,cd,ok]=polarEval(pol,a,Re);
 Cn=cl.*co-cd.*s; Ct=cl.*s+cd.*co;
 ratio=max(0,min(3,Ct./max(Cn,.05)/k^2)); W=U./(co+ratio.*s);
end
Re=p.rho*W.*c/p.mu; [cl,cd,ok]=polarEval(pol,a,Re);
Cn=cl.*co-cd.*s; Ct=cl.*s+cd.*co;
Ftip=2/pi*acos(exp(-g.B/2*(p.R-r)./(r.*max(s,1e-5))));
Froot=2/pi*acos(exp(-g.B/2*(r-p.rh)./(p.rh*max(s,1e-5))));
F=max(.05,Ftip.*Froot); f=g.B*c./(2*pi*r).*Cn-4*F.*s.^2/k^2;
end
function [co,sh]=screens(p,z,V)
i=max(z.Im,z.Pe/V); valid=z.valid&z.Vm<=V&z.T>0;
charge=(p.rotors*z.Pe+p.auxW)/V*p.hoverSec/3600;
co=valid&i<=p.I_cont&charge<=p.capacity_Ah*p.usableFraction; sh=valid&i<=p.I_short;
end
function [m,t]=metrics(p,z)
v=unique([p.volts p.V p.lowV]); a=zeros(numel(v),7);
for j=1:numel(v)
 [co,sh]=screens(p,z,v(j)); tc=max([0;z.T(co)]); ts=max([0;z.T(sh)]);
 mc=p.rotors*tc/p.g; ms=p.rotors*ts/p.g;
 a(j,:)=[v(j),tc,ts,mc,ms,min(mc,ms/p.TWR),sum(co)];
end
t=array2table(a,'VariableNames',{'Voltage_V','MaxContinuousSample_N','MaxShortSample_N','ContinuousMass_kg','ShortLiftMass_kg','CombinedMass_kg','ContinuousValidSamples'});
n=find(v==p.V,1); l=find(v==p.lowV,1);
[hp,hi,hr,found,nomQ]=hoverPoint(p,z,p.V);
[lp,li,lr,lf,lq]=hoverPoint(p,z,p.lowV);
m=[a(n,2:3),a(l,2:3),hp,hi,hr,found,sum(z.valid),a(n,6),a(l,6),lp,li,lr,lf,lq,nomQ];
end
function [power,bus,rpm,found,qmAh]=hoverPoint(p,z,V)
[co,~]=screens(p,z,V); ix=find(co&z.T>=p.T_hover&z.T<=1.003*p.T_hover);
power=NaN; bus=NaN; rpm=NaN; qmAh=NaN; found=~isempty(ix);
if found
 [power,j]=min(z.Pe(ix)); j=ix(j); bus=power/V; rpm=z.rpm(j);
 qmAh=1000*(p.rotors*power+p.auxW)/V*p.hoverSec/3600;
end
end
function writeMap(p,z,file)
[co,sh]=screens(p,z,p.V);
[lo,ls]=screens(p,z,p.lowV);
t=table(z.rpm,z.T,z.Tr,z.Q,z.Pe,z.Im,z.Pe/p.V,z.Vm/p.V,z.valid,co,sh,z.ReBad,z.PolarBad,z.SolverBad,z.ForceBad,lo,ls,...
'VariableNames',{'RPM','TotalThrust_N','RotorThrust_N','Torque_Nm','Electrical_W','MotorEquivalent_A','Bus_A','Duty','ModelValid','WithinContinuousScreen','WithinShortScreen','ReBad','PolarGapBad','SolverBad','ForceBad','LowVoltageContinuous','LowVoltageShort'});
writetable(t,file);
end
function pol=loadPolars(folder)
pol=struct('name',{},'Re',{},'d',{});
files=dir(fullfile(folder,'*_Re*.txt'));
names={};
for i=1:numel(files)
 tok=regexp(files(i).name,'^(.*)_Re\d+\.txt$','tokens','once');
 if ~isempty(tok), names{end+1}=tok{1}; end
end
names=unique(names,'stable');
for i=1:numel(names)
 re=[]; d={}; files=dir(fullfile(folder,[names{i} '_Re*.txt']));
 for j=1:numel(files)
  tok=regexp(files(j).name,'_Re(\d+)\.txt$','tokens','once'); if isempty(tok),continue;end
  file=fullfile(folder,files(j).name); raw=fileread(file);
  if ~isempty(regexpi(raw,'SYNTHETIC|SURROGATE|DEMO_NOT_XFOIL','once')),continue;end
  x=readPolar(file); if size(x,1)>=8, re(end+1)=str2double(tok{1}); d{end+1}=x; end
 end
 [re,ix]=sort(re); if numel(re)>=2, pol(end+1)=struct('name',names{i},'Re',re,'d',{d(ix)}); end
end
end
function d=readPolar(file)
fid=fopen(file,'r'); assert(fid>=0); guard=onCleanup(@()fclose(fid)); d=[]; started=false;
while ~feof(fid)
 s=fgetl(fid); if ~ischar(s),break;end
 if ~started, started=~isempty(regexp(s,'^\s*-{3,}\s+-{3,}','once')); continue;end
 v=sscanf(s,'%f'); if numel(v)>=5&&all(isfinite(v(1:3)))&&v(3)>0,d(end+1,:)=v(1:3)';end
end
if ~isempty(d),[~,ix]=unique(d(:,1));d=d(ix,:);end
end
function [cl,cd,ok]=polarEval(pol,a,re)
cl=zeros(size(a)); cd=cl; ok=false(size(a)); L=log(pol.Re); nr=numel(L);
for j=1:nr-1
 mask=re>=pol.Re(j)&re<pol.Re(j+1);
 if j==1,mask=mask|re<pol.Re(1);end
 if j==nr-1,mask=mask|re>=pol.Re(end);end
 if ~any(mask(:)),continue;end
 aa=a(mask); rr=re(mask); [c1,d1,o1]=alphaEval(pol.d{j},aa);[c2,d2,o2]=alphaEval(pol.d{j+1},aa);
 t=max(0,min(1,(log(max(rr,1))-L(j))/(L(j+1)-L(j))));
 cl(mask)=(1-t).*c1+t.*c2;cd(mask)=(1-t).*d1+t.*d2;
 ok(mask)=((o1&(o2|t<1e-9))|(o2&t>1-1e-9))&rr>=pol.Re(1)&rr<=pol.Re(end)&pol.Re(j+1)/pol.Re(j)<=2.01;
end
end
function [cl,cd,ok]=alphaEval(d,a)
x=d(:,1); ac=max(x(1),min(x(end),a)); cl=interp1(x,d(:,2),ac,'linear');cd=max(1e-5,interp1(x,d(:,3),ac,'linear'));
left=interp1(x,x,ac,'previous');right=interp1(x,x,ac,'next');
ok=a>=x(1)&a<=x(end)&right-left<=1.0001;
end
function [diam,success]=exportCAD(root,polarFolder,out,pol,p,g)
diam=NaN; success=false;
try
 r=linspace(p.rh,p.R,81); % dense sampled geometry, not a solid CAD certificate
 [c,b]=geometry(p,g,r); B=g.B;
 x=(1-cos(linspace(0,pi,101)'))/2;
 xy=sectionCoordinates(root,polarFolder,pol.name,x);
 folder=fullfile(out,'CAD_Sections'); mkdir(folder);
 X=[];Y=[];Z=[];
 for i=1:numel(r)
  y=(xy(:,1)-.25)*c(i); z=xy(:,2)*c(i);
  X(:,i)=repmat(r(i)*1000,size(y)); Y(:,i)=1000*(y*cosd(b(i))-z*sind(b(i))); Z(:,i)=1000*(y*sind(b(i))+z*cosd(b(i)));
  writetable(table(X(:,i),Y(:,i),Z(:,i),'VariableNames',{'Radial_X_mm','Tangential_Y_mm','Axial_Z_mm'}),fullfile(folder,sprintf('section_%03d.csv',i)));
 end
 [~,le]=min(xy(:,1)); [~,te]=max(xy(:,1));
 writetable(table(r(:)*1000,c(:)*1000,b(:),Y(le,:)',Y(te,:)',Z(le,:)',Z(te,:)','VariableNames',{'Radius_mm','Chord_mm','Twist_deg','LE_Y_mm','TE_Y_mm','LE_Z_mm','TE_Z_mm'}),fullfile(out,'edge_geometry.csv'));
 writetable(table(r(:)*1000,repmat({pol.name},numel(r),1),'VariableNames',{'Radius_mm','Airfoil'}),fullfile(out,'airfoil_distribution.csv'));
 try
  f=figure('Color','w','Name','V7.1 planform'); plot(X(le,:),Y(le,:),'-',X(te,:),Y(te,:),'-'); axis equal;grid on;xlabel('Radius [mm]');ylabel('Tangential [mm]');legend('Leading edge','Trailing edge');saveas(f,fullfile(out,'planform.png'));
 catch e, warning('Planform plot: %s',e.message); end
 diam=2*max(hypot(X(:),Y(:))); success=true;
 fprintf('Sampled rotating envelope: %.3f mm; strictly below 230: %d\n',diam,diam<230);
 try
  f=figure('Color','w','Name','V7.1 aerodynamic surface'); hold on;
  for j=0:B-1,a=2*pi*j/B;surf(X*cos(a)-Y*sin(a),X*sin(a)+Y*cos(a),Z,'EdgeColor','none');end
  axis equal; grid on; view(35,25); xlabel('X [mm]');ylabel('Y [mm]');zlabel('Z [mm]');title('Aerodynamic sections only - not validated manufacturing geometry');camlight; lighting gouraud;saveas(f,fullfile(out,'blade_3d.png'));
 catch e, warning('CAD preview: %s',e.message); end
catch e, warning('CAD export failed: %s',e.message); end
end
function xy=sectionCoordinates(root,polarFolder,name,x)
if startsWith(name,'NACA')&&numel(name)==8
 m=str2double(name(5))/100; p=str2double(name(6))/10; t=str2double(name(7:8))/100;
 yc=zeros(size(x));dy=yc;
 if m>0&&p>0&&p<1
  q=x<p;yc(q)=m/p^2*(2*p*x(q)-x(q).^2);dy(q)=2*m/p^2*(p-x(q));
  yc(~q)=m/(1-p)^2*((1-2*p)+2*p*x(~q)-x(~q).^2);dy(~q)=2*m/(1-p)^2*(p-x(~q));
 end
 yt=5*t*(.2969*sqrt(x)-.126*x-.3516*x.^2+.2843*x.^3-.1015*x.^4);
 % Common chordwise grid approximation (vertical thickness).
 xy=[flipud([x,yc+yt]); x(2:end),yc(2:end)-yt(2:end)];return
end
file=fullfile(polarFolder,[name '.dat']);
if ~isfile(file), file=fullfile(root,'Airfoil_Data',[name '.dat']);end
assert(isfile(file),'Missing Selig coordinates: %s',name);
fid=fopen(file,'r');assert(fid>=0);guard=onCleanup(@()fclose(fid));raw=[];
while ~feof(fid),s=fgetl(fid);if ~ischar(s),break;end;v=sscanf(s,'%f');if numel(v)==2&&v(1)>=-.1&&v(1)<=1.1&&abs(v(2))<.5,raw(end+1,:)=v';end,end
assert(size(raw,1)>=20,'Invalid coordinate file %s',name);
[~,le]=min(raw(:,1));assert(le>4&&le<size(raw,1)-4,'Expected Selig TE-LE-TE coordinates');
a=raw(1:le,:);b=raw(le:end,:);u=surfaceInterp(a,x);l=surfaceInterp(b,x);
if mean(u)<mean(l),tmp=u;u=l;l=tmp;end
assert(all(u>=l-1e-4),'Crossed surfaces %s',name);
xy=[flipud([x,u]);x(2:end),l(2:end)];
end
function y=surfaceInterp(a,x)
[x0,ix]=unique(a(:,1)); y0=a(ix,2);
assert(min(x0)<.025&&max(x0)>.975,'Incomplete chord coordinates');
y=interp1(x0,y0,max(min(x0),min(max(x0),x)),'pchip');
end

function compareControls(p,out)
% Use the best refined two-blade single-airfoil reference at this exact mass/D.
base=fullfile(out,'B2_single'); q=load(fullfile(base,'search_state.mat'),'G','F','pol');
t=readtable(fullfile(base,'finalists_128.csv')); id=t.ID(1);
ref=q.G{id}; foil=q.pol(q.F(id)); rpm=linspace(2000,max(p.volts)*p.KV,241);
rows={};
for mode={'same_chord','equal_solidity'}
 for B=2:4
  g=ref;g.B=B;
  if strcmp(mode{1},'equal_solidity'), scale=2/B;g.cRoot=g.cRoot*scale;g.cMax=g.cMax*scale;g.cTip=g.cTip*scale;end
  ok=geomOK(p,g); m=NaN(1,17); if ok,[m,~]=evaluate(p,g,foil,rpm,128,p.kD);end
  pass=ok&&m(8)>0&&m(15)>0&&m(10)>=p.mass&&m(11)>=p.mass;
  rows(end+1,:)={mode{1},B,foil.name,ok,pass,m(12),m(14),m(3),m(4),m(16)};
 end
end
writetable(cell2table(rows,'VariableNames',{'Control','Blades','Airfoil','GeometryOK','RobustPass','LowHover_W','LowHoverRPM','LowCont_N','LowShort_N','MissionUsed_mAh'}),fullfile(out,'blade_count_controls.csv'));
end
