function Run_Design_V5(mode,dataRoot,designMass,diameter_mm)
% V5: expanded UIUC catalog, balanced search and per-airfoil high-resolution review.
% Numerical research only. XFOIL, duct, motor and thermal models unvalidated.
% Run_Design_V5('quick',[],.857,227); baseline: Run_Design_V5('full',[],.620,230).
root=fileparts(mfilename('fullpath'));
if nargin<1 || isempty(mode), mode='full'; end
if nargin<2 || isempty(dataRoot), dataRoot=fullfile(root,'V5_data'); end
if nargin<3 || isempty(designMass), designMass=.857; end
if nargin<4 || isempty(diameter_mm), diameter_mm=227; end
assert(isscalar(diameter_mm)&&isfinite(diameter_mm)&&diameter_mm>40&&diameter_mm<=230,'Diameter in mm, <=230 (230 historical comparison only)');
assert(isfolder(dataRoot),'Run Prepare_V5_Airfoils first.');
[ok,attr]=fileattrib(dataRoot); assert(ok); dataRoot=attr.Name;
assert(isscalar(designMass)&&isfinite(designMass)&&designMass>0,'Invalid design mass');
assert(any(strcmpi(mode,{'quick','full'})),'Use quick or full.');
rng(2004,'twister');
p=struct('mass',2,'g',9.80665,'rotors',2,'D',.230,'R',.115,'rh',.020,...
 'rho',1.225,'mu',1.81e-5,'TWR',1.25,'KV',980,'Rm',.123,'I0',.7,...
 'etaESC',.96,'V',11.1,'I_cont',10,'I_short',20,'kD',1.25,'capacity_Ah',2.2);
% Fixed common hardware assumptions for reproducible comparison.
p.D=diameter_mm/1000;
p.mass=designMass; p.hoverSec=120; p.usableFraction=.80; p.auxW=5; % provisional total auxiliary power
p.R=p.D/2; p.Kt=60/(2*pi*p.KV); p.T_hover=p.mass*p.g/p.rotors;
p.T_peak=p.T_hover*p.TWR; p.volts=unique([9.9 10.5 p.V 11.7 12.6]);
p.lowV=10.5; p.kn=linspace(p.rh,p.R,6);
assert(p.rh>0 && p.rh<p.R && p.kD>=1 && p.kD<=2 && p.I_cont>0 && p.I_short>=p.I_cont);
pol=loadPolars(fullfile(dataRoot,'Airfoil_Data'));
[expected,reGrid]=V5_AirfoilCatalog();
assert(numel(pol)==numel(expected),'Incomplete V5 catalog. Run Prepare_V5_Airfoils first.');
for f=1:numel(pol), assert(isequal(pol(f).Re,reGrid),'Missing polar Reynolds condition for %s',pol(f).name); end
out=fullfile(dataRoot,[sprintf('Results_V5_%dg_%dmm_',round(1000*p.mass),round(diameter_mm)) datestr(now,'yyyymmdd_HHMMSS_FFF')]); mkdir(out);
fprintf('V5 mission %s | %.0f g | %.0f mm | %.2f V | kD %.2f\n',mode,p.mass*1000,p.D*1000,p.V,p.kD);
if strcmpi(mode,'quick'), nGlobal=3; nGen=1; nChild=8; nFinal=4; nRPM=60;
else, nGlobal=12; nGen=4; nChild=24; nFinal=12; nRPM=90; end
rpm=linspace(2000,max(p.volts)*p.KV,nRPM);
G={}; F=[]; stage={}; M=[]; O=[]; attempts=zeros(numel(pol),1); % O: maximize continuous/short mass, minimize hover demand
% Light-load templates and E387 seed checked using archived Re>=30000 polars.
for f=1:numel(pol)
 rng(2004,'twister'); % identical template and random proposal budget per foil
 for B=2:4
  for sc=[1.0 1.25 1.5]
   for n0=[4500 6500 8500]
    for a0=[2.5 4.5]
     gg=makeGeom(B,sc,n0,a0); gg.delta(6)=5; add(gg,f,'light_template');
    end
   end
  end
  if B==2
   gg=makeGeom(B,1.5,8500,3.5); gg.delta=[10 2 0 0 0 5 zeros(1,6)]; add(gg,f,'wide_root_seed');
  end
  for j=1:nGlobal
   g=makeGeom(B,.9+.7*rand,4000+6000*rand,1.5+5*rand);
   g.delta=[5+3*randn,2+3*randn,3*randn(1,3),5+2*randn,2*randn(1,6)];
   add(g,f,'global');
  end
 end
end
% Balanced local search: identical number of proposals per foil and generation.
% Rank within foil, not globally. Geometry validity may reduce accepted counts.
for gen=1:nGen
 for f=1:numel(pol)
  rng(2004+gen,'twister');
  group=find(F==f);
  if isempty(group), continue; end
  ix=group(pareto(O(group,:)));
  [~,rank]=sort(score(M(group,:),p));
  pool=unique([ix(:);group(rank(1:min(15,end)))],'stable');
  for j=1:nChild
   a=pool(randi(numel(pool))); g=G{a};
   same=pool(reshape(cellfun(@(x)x.B==g.B,G(pool)),[],1));
   if ~isempty(same) && rand<.45
    bb=G{same(randi(numel(same)))};
    [ca,ba]=geometry(p,g,p.kn); [cb,bbAngle]=geometry(p,bb,p.kn);
    w=rand; c=w*ca+(1-w)*cb; t=w*ba+(1-w)*bbAngle;
    base=g; base.delta=zeros(1,12); [c0,t0]=geometry(p,base,p.kn);
    g.delta=[1000*(c-c0),t-t0];
   end
   scale=1.4/(1+.45*(gen-1));
   g.delta=g.delta+scale*[3*randn(1,6),2*randn(1,6)];
   add(g,f,sprintf('generation_%d',gen));
  end
 end
 fprintf('Generation %d: %d accepted geometries\n',gen,size(M,1));
end
assert(~isempty(G),'No valid geometry candidates.');
names={'NomCont_N','NomShort_N','LowCont_N','LowShort_N','Hover_W','Hover_A','HoverRPM','HoverFound','ValidSamples','NomMass_kg','LowMass_kg','LowHover_W','LowHoverBus_A','LowHoverRPM','LowHoverFound','MissionUsed_mAh','NomMissionUsed_mAh'};
tab=array2table(M,'VariableNames',names);
tab.ID=(1:height(tab))'; tab.Airfoil=arrayfun(@(f)pol(f).name,F,'UniformOutput',false);
tab.Blades=reshape(cellfun(@(g)g.B,G),[],1); tab.Stage=stage;
tab.Pareto=false(height(tab),1); tab.Pareto(pareto(O))=true;
tab.Score=score(M,p);
tab.NominalPass=tab.NomMass_kg>=p.mass & tab.HoverFound>0;
tab.LowVoltagePass=tab.LowMass_kg>=p.mass & tab.LowHoverFound>0;
tab.RobustPass=tab.NominalPass & tab.LowVoltagePass;
tab=sortrows(tab,{'RobustPass','NominalPass','Score'},{'descend','descend','ascend'});
writetable(tab,fullfile(out,'candidate_rankings.csv'));
writetable(tab(tab.Pareto,:),fullfile(out,'pareto_front.csv'));
save(fullfile(out,'search_state.mat'),'G','F','M','p','stage');
% Re-evaluate finalists on dense RPM grids and 64 sections. No interpolation
% across invalid samples. Coarse search passes are never final passes.
ids=[];
for f=1:numel(pol)
 sub=tab(strcmp(tab.Airfoil,pol(f).name),:);
 if ~isempty(sub), ids=[ids;sub.ID(1:min(nFinal,height(sub)))]; end %#ok<AGROW>
end
assert(~isempty(ids),'No finalists at 64 sections.');
dense=unique([linspace(2000,max(p.volts)*p.KV,241),rpm]);
MF=[]; maps=cell(numel(ids),1);
for j=1:numel(ids)
 [MF(j,:),maps{j}]=evaluate(p,G{ids(j)},pol(F(ids(j))),dense,64,p.kD);
end
ft=array2table(MF,'VariableNames',names); ft.ID=ids;
ft.Airfoil=arrayfun(@(i)pol(F(i)).name,ids,'UniformOutput',false);
ft.Blades=arrayfun(@(i)G{i}.B,ids);
ft.NominalPass=ft.NomMass_kg>=p.mass & ft.HoverFound>0;
ft.LowVoltagePass=ft.LowMass_kg>=p.mass & ft.LowHoverFound>0; ft.RobustPass=ft.NominalPass&ft.LowVoltagePass;
ft.Score=score(MF,p); ft=sortrows(ft,{'RobustPass','NominalPass','Score'},{'descend','descend','ascend'});
writetable(ft,fullfile(out,'finalists_64.csv'));
% Check up to three leading finalists at 128 stations. The final selection
% is based on these results; compare 32/64/128 independently.
ids128=[];
for f=1:numel(pol)
 sub=ft(strcmp(ft.Airfoil,pol(f).name),:);
 if ~isempty(sub), ids128=[ids128;sub.ID(1:min(3,height(sub)))]; end %#ok<AGROW>
end
H=[]; maps128=cell(numel(ids128),1);
for j=1:numel(ids128)
 [H(j,:),maps128{j}]=evaluate(p,G{ids128(j)},pol(F(ids128(j))),dense,128,p.kD);
end
ht=array2table(H,'VariableNames',names); ht.ID=ids128;
ht.Airfoil=arrayfun(@(i)pol(F(i)).name,ids128,'UniformOutput',false);
ht.Blades=arrayfun(@(i)G{i}.B,ids128);
ht.NominalPass=ht.NomMass_kg>=p.mass & ht.HoverFound>0;
ht.LowVoltagePass=ht.LowMass_kg>=p.mass & ht.LowHoverFound>0; ht.RobustPass=ht.NominalPass&ht.LowVoltagePass;
ht.Score=score(H,p);
% Compare 64/128 envelopes and hover currents for every finalist.
[found,loc]=ismember(ht.ID,ft.ID); assert(all(found));
prev=ft{loc,names}; curr=ht{:,names};
cols=1:4;
ht.EnvelopeConverged=all(isfinite(prev(:,cols))&isfinite(curr(:,cols))&curr(:,cols)>0 & ...
 abs(curr(:,cols)-prev(:,cols))./max(abs(curr(:,cols)),.01)<.03,2);
cols=[5 12];
ht.HoverPowerConverged=all(isfinite(prev(:,cols))&isfinite(curr(:,cols)) & ...
 abs(curr(:,cols)-prev(:,cols))./max(abs(curr(:,cols)),.01)<.03,2);
ht.VerifiedRobustPass=ht.RobustPass & ht.EnvelopeConverged & ht.HoverPowerConverged;
ht=sortrows(ht,{'VerifiedRobustPass','RobustPass','NominalPass','Score'},{'descend','descend','descend','ascend'});
writetable(ht,fullfile(out,'finalists_128.csv'));
rows={}; bestRows=[];
for f=1:numel(pol)
 name=pol(f).name; sub=tab(strcmp(tab.Airfoil,name),:);
 sub128=ht(strcmp(ht.Airfoil,name),:);
 eligible=sub(sub.RobustPass,:);
 best=NaN; if ~isempty(eligible), best=min(eligible.LowHover_W); end
 verified=sub128(sub128.VerifiedRobustPass,:);
 best128=NaN; bestID=NaN;
 if ~isempty(verified), [best128,k]=min(verified.LowHover_W); bestID=verified.ID(k); end
 k=find(strcmp(ht.Airfoil,name),1); if ~isempty(k), bestRows=[bestRows;k]; end %#ok<AGROW>
 rows(end+1,:)={name,attempts(f),height(sub),sum(sub.RobustPass),best,height(sub128),sum(sub128.VerifiedRobustPass),best128,bestID}; %#ok<AGROW>
end
summary=cell2table(rows,'VariableNames',{'Airfoil','Proposals','Evaluated','CoarsePass','BestCoarseHover_W','Refined128','Verified128Pass','BestVerifiedHover_W','BestVerifiedID'});
writetable(summary,fullfile(out,'airfoil_screening.csv'));
writetable(ht(bestRows,:),fullfile(out,'airfoil_best_128.csv'));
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
if ht.LowHoverFound(1) && isfinite(ht.LowHoverRPM(1))
 [~,local]=solveMap(p,g,foil,ht.LowHoverRPM(1),128,p.kD);
 writetable(local,fullfile(out,'hover_local_operating_points.csv'));
end
dm=[]; for k=[1 1.25 1.5 2]
 [m,~]=evaluate(p,g,foil,dense,64,k); dm(end+1,:)=[k,m]; %#ok<AGROW>
end
writetable(array2table(dm,'VariableNames',[{'DuctRatio'},names]),fullfile(out,'duct_sensitivity.csv'));
r=linspace(p.rh,p.R,20); [c,b]=geometry(p,g,r); [kc,kb]=geometry(p,g,p.kn);
writetable(table(r(:)*1000,c(:)*1000,b(:),'VariableNames',{'Radius_mm','Chord_mm','BladeAngle_deg'}),fullfile(out,'blade_geometry.csv'));
writetable(table(p.kn(:)*1000,kc(:)*1000,kb(:),'VariableNames',{'Radius_mm','Chord_mm','BladeAngle_deg'}),fullfile(out,'control_points.csv'));
exportCAD(dataRoot,out,foil.name,r,c,b,g.B);
coverage={}; for f=1:numel(pol), for j=1:numel(pol(f).Re)
 d=pol(f).d{j}; coverage(end+1,:)={pol(f).name,pol(f).Re(j),size(d,1),min(d(:,1)),max(d(:,1)),max(diff(d(:,1)))}; %#ok<AGROW>
end,end
writetable(cell2table(coverage,'VariableNames',{'Airfoil','Re','Rows','AlphaMin','AlphaMax','MaxAlphaGap'}),fullfile(out,'polar_coverage.csv'));
status='NO VERIFIED NUMERICAL PASS AMONG REFINED CANDIDATES';
if ht.RobustPass(1), meshOK=meshOK && all(isfinite(mesh(2:3,[6 13])),'all') && all(abs(mesh(3,[6 13])-mesh(2,[6 13]))./max(abs(mesh(3,[6 13])),.01)<.03); end
if ht.VerifiedRobustPass(1) && meshOK, status='ROBUST NUMERICAL SCREEN PASS ONLY'; end
fid=fopen(fullfile(out,'summary.txt'),'w'); assert(fid>=0);
fprintf(fid,'%s\nCandidate %d: %s, %d blades\nEvaluated %d, refined %d at 64, %d at 128 sections\n',status,id,foil.name,g.B,height(tab),height(ft),height(ht));
fprintf(fid,'Nominal combined mass %.3f kg; low-voltage combined mass %.3f kg at %.2f V\n',ht.NomMass_kg(1),ht.LowMass_kg(1),p.lowV);
fprintf(fid,'Nominal continuous/short sampled thrust %.3f / %.3f N\n',ht.NomCont_N(1),ht.NomShort_N(1));
fprintf(fid,'Nominal rotor diameter %.1f mm (actual sweep still requires CAD check)\n',diameter_mm);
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
 f=figure('Color','w','Name','V5 Airfoil Comparison'); bar(categorical(summary.Airfoil),summary.BestVerifiedHover_W); ylabel('Verified hover input power [W/motor]'); grid on; xtickangle(45); saveas(f,fullfile(out,'airfoil_power_comparison.png'));
 f=figure('Color','w','Name','V5 Pareto'); scatter(tab.NomMass_kg,tab.LowMass_kg,18,tab.Score,'filled'); hold on;
 scatter(tab.NomMass_kg(tab.Pareto),tab.LowMass_kg(tab.Pareto),50,'k'); grid on; xlabel('Nominal combined mass [kg]'); ylabel('10.5 V combined mass [kg]'); colorbar; saveas(f,fullfile(out,'pareto.png'));
 f=figure('Color','w','Name','V5 geometry'); subplot(2,1,1); plot(r*1000,c*1000,'-',p.kn*1000,kc*1000,'o'); ylabel('Chord [mm]'); grid on; subplot(2,1,2); plot(r*1000,b,'-',p.kn*1000,kb,'o'); xlabel('Radius [mm]'); ylabel('Blade angle [deg]'); grid on; saveas(f,fullfile(out,'geometry.png'));
 f=figure('Color','w','Name','V5 reachable envelope'); y=z.T; y(~z.valid)=NaN; [co,sh]=screens(p,z,p.V); a=y; a(~co)=NaN; d=y; d(~sh)=NaN;
 plot(z.rpm,y,'--','DisplayName','Aerodynamic only'); hold on; plot(z.rpm,d,'.-','DisplayName','Short screen'); plot(z.rpm,a,'.-','DisplayName','Continuous screen'); yline(p.T_hover,':','Hover'); yline(p.T_peak,':','Peak'); grid on; xlabel('RPM'); ylabel('Single duct thrust [N]'); legend('Location','best'); saveas(f,fullfile(out,'performance.png'));
 f=figure('Color','w','Name','V5 voltage mass'); plot(vtab.Voltage_V,vtab.CombinedMass_kg,'o-',vtab.Voltage_V,vtab.ShortLiftMass_kg,'s-'); grid on; xlabel('Loaded voltage [V]'); ylabel('Mass [kg]'); legend('Combined screen','Short lift only'); saveas(f,fullfile(out,'voltage_mass.png'));
catch e, warning('Plot export: %s',e.message); end
type(fullfile(out,'summary.txt'));
[~,folder]=fileparts(out); archive=[out '.zip']; zip(archive,folder,dataRoot);
fprintf('Results: %s\nZIP: %s\n',out,archive);
 function add(g,f,label)
  attempts(f)=attempts(f)+1;
  if ~geomOK(p,g), return; end
  [m,~]=evaluate(p,g,pol(f),rpm,32,p.kD);
  G{end+1}=g; F(end+1,1)=f; stage{end+1,1}=label;
  M(end+1,:)=m; hp=m(12); if ~isfinite(hp), hp=1e4; end
  O(end+1,:)=[hp,-m(10),-m(11),-m(4)];
 end
end

function g=makeGeom(B,s,n,a)
g=struct('B',B,'s',s,'n',n,'a',a,'delta',zeros(1,12));
end
function [c,b]=geometry(p,g,r)
x=r/p.R;
c=g.s*interp1([p.rh/p.R .30 .45 .60 .75 .90 1],[.020 .027 .028 .025 .020 .013 .006],x,'pchip');
vi=sqrt(p.kD*p.T_hover/(2*p.rho*pi*(p.R^2-p.rh^2)));
b=atan2d(vi,g.n*2*pi/60*r)+g.a;
c=c+interp1(p.kn,g.delta(1:6),r,'pchip')/1000;
b=b+interp1(p.kn,g.delta(7:12),r,'pchip');
end
function yes=geomOK(p,g)
r=linspace(p.rh,p.R,100); [c,b]=geometry(p,g,r);
yes=all(isfinite(c)&isfinite(b)&c>=.005&c<=.045&b>=3&b<=48&g.B*c./(2*pi*r)<=.90) && all(abs(diff(c)./diff(r))<=1.8) && all(abs(diff(b)./diff(r))<=2500);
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
function [m,z]=evaluate(p,g,pol,rpm,n,k)
z=solveMap(p,g,pol,rpm,n,k);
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
if exist('extra','var')
 fn=fieldnames(z); for ii=1:numel(fn), z.(fn{ii})=[z.(fn{ii});extra.(fn{ii})];end
 [~,ord]=sort(z.rpm); for ii=1:numel(fn), vv=z.(fn{ii});z.(fn{ii})=vv(ord);end
end
[m,~]=metrics(p,z);
end
function [z,detail]=solveMap(p,g,pol,rpm,n,k)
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
 assert(numel(rpm)==1,'Local output requires a single RPM');
 detail=table(r(:)*1000,c(:)*1000,b(:),U(:),W(:),phi(:),B(:)-phi(:),Re(:),cl(:),cd(:),ok(:),solveOK(:),forceOK(:), ...
 'VariableNames',{'Radius_mm','Chord_mm','BladeAngle_deg','TangentialSpeed_mps','RelativeSpeed_mps','InflowAngle_deg','Alpha_deg','Re','CL','CD','PolarValid','SolverValid','ForceValid'});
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
t=table(z.rpm,z.T,z.Tr,z.Q,z.Pe,z.Im,z.Pe/p.V,z.Vm/p.V,z.valid,co,sh,z.ReBad,z.PolarBad,z.SolverBad,z.ForceBad,...
'VariableNames',{'RPM','TotalThrust_N','RotorThrust_N','Torque_Nm','Electrical_W','MotorEquivalent_A','Bus_A','Duty','ModelValid','WithinContinuousScreen','WithinShortScreen','ReBad','PolarGapBad','SolverBad','ForceBad'});
writetable(t,file);
end
function pol=loadPolars(folder)
pol=struct('name',{},'Re',{},'d',{}); [names,~]=V5_AirfoilCatalog();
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
function exportCAD(root,out,name,r,c,b,B)
 file=fullfile(root,'Airfoil_Data',[name '.dat']); if ~isfile(file),warning('No airfoil coordinates; CAD skipped.');return;end
 fid=fopen(file,'r'); assert(fid>=0); guard=onCleanup(@()fclose(fid)); xy=[];
 while ~feof(fid),s=fgetl(fid);if ~ischar(s),break;end;v=sscanf(s,'%f');if numel(v)==2&&v(1)>=-.1&&v(1)<=1.1&&abs(v(2))<.5,xy(end+1,:)=v';end,end
if size(xy,1)<20,warning('CAD skipped: invalid coordinates.');return;end
folder=fullfile(out,'CAD_Sections');mkdir(folder); X=[];Y=[];Z=[];
for i=1:numel(r)
 y=(xy(:,1)-.25)*c(i);z=xy(:,2)*c(i);
 X(:,i)=repmat(r(i)*1000,size(y));Y(:,i)=1000*(y*cosd(b(i))-z*sind(b(i)));Z(:,i)=1000*(y*sind(b(i))+z*cosd(b(i)));
 writetable(table(X(:,i),Y(:,i),Z(:,i),'VariableNames',{'Radial_X_mm','Tangential_Y_mm','Axial_Z_mm'}),fullfile(folder,sprintf('section_%02d.csv',i)));
end
try
 f=figure('Color','w','Name','V5 aerodynamic surface');hold on;
 for k=0:B-1,a=2*pi*k/B;surf(X*cos(a)-Y*sin(a),X*sin(a)+Y*cos(a),Z,'EdgeColor','none');end
 axis equal;grid on;view(35,25);xlabel('X [mm]');ylabel('Y [mm]');zlabel('Z [mm]');title('Aerodynamic surfaces only - not manufacturing geometry');camlight;lighting gouraud;saveas(f,fullfile(out,'blade_3d.png'));
catch e, warning('CAD preview: %s',e.message);end
end
