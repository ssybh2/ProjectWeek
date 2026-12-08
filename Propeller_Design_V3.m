function Propeller_Design_V3(p,root,out)
% V3: local constrained search using 6 independent chord and 6 twist offsets.
% Same approximate BEM/duct/motor model as V2; no physical validation implied.
assert(~p.useSurrogate,'V3 requires XFOIL data, not the demonstration polar.');
assert(p.rh>0 && p.rh<p.R && p.kD>=1 && p.kD<=2);
polars=loadPolars(p,root); assert(~isempty(polars),'No usable XFOIL polars. Keep the existing Airfoil_Data folder.');
% Report polar coverage, including gaps, without pretending to validate XFOIL.
coverage={};
for f=1:numel(polars)
    for j=1:numel(polars(f).Re)
        d=polars(f).data{j}; coverage(end+1,:)={polars(f).name,polars(f).Re(j),size(d,1),min(d(:,1)),max(d(:,1)),max(diff(d(:,1))),sum(diff(d(:,1))>1.0001)}; %#ok<AGROW>
    end
end
writetable(cell2table(coverage,'VariableNames',{'Airfoil','Re','Rows','AlphaMin','AlphaMax','MaxAlphaGap','GapsOver1deg'}),fullfile(out,'polar_coverage.csv'));
% Seed from V2 rankings when available (never trust old performance values).
oldfile=fullfile(root,'Results','candidate_rankings.csv'); old=table();
if isfile(oldfile), old=readtable(oldfile,'TextType','string'); end
rows=[]; geoms={}; labels={}; stages={}; hoverPoints={}; peakPoints={};
for f=1:numel(polars)
    for B=p.blades
        g=makeGeom(p,B,1.25,8500,5); guess=8500;
        needed={'Airfoil','Blades','ChordScale','DesignRPM','DesignAlpha_deg','HoverRPM'};
        if all(ismember(needed,old.Properties.VariableNames))
            ix=find(strcmpi(string(old.Airfoil),polars(f).name)&old.Blades==B,1);
            if ~isempty(ix)
                g=makeGeom(p,B,old.ChordScale(ix),old.DesignRPM(ix),old.DesignAlpha_deg(ix)); guess=old.HoverRPM(ix);
            end
        end
        if ~geometryOK(p,g), g=makeGeom(p,B,1,8500,5); end
        if ~geometryOK(p,g), continue; end
        add(g,f,guess,'seed');
    end
end
assert(~isempty(rows),'No valid starting geometry within V3 geometry bounds.');
% Refine top distinct blade/airfoil combinations. Local search, not global optimum.
[~,order]=sortrows([~logical(rows(:,end-1)),rows(:,end)],[1 2]);
seeds=order(1:min(p.v3Seeds,numel(order)));
for s=1:numel(seeds)
    idx=seeds(s); f=rows(idx,1); g=geoms{idx};
    fprintf('\nRefining seed %d/%d: %s / %d blades\n',s,numel(seeds),polars(f).name,g.B);
    for pass=1:numel(p.v3ChordSteps)
        step=[repmat(p.v3ChordSteps(pass),1,6),repmat(p.v3TwistSteps(pass),1,6)];
        for j=1:12
            start=idx; base=geoms{start};
            for sign=[-1 1]
                trial=base; trial.delta(j)=trial.delta(j)+sign*step(j);
                if ~geometryOK(p,trial), continue; end
                ni=add(trial,f,rows(start,6),'refine');
                if better(rows(ni,:),rows(idx,:)), idx=ni; end
            end
        end
        fprintf('  pass %d: evaluated %d candidates; best local score %.3f\n',pass,size(rows,1),rows(idx,end));
    end
end
v={'PolarIndex','Blades','SeedChordScale','SeedDesignRPM','SeedDesignAlpha_deg','HoverRPM','Hover_N','Hover_W','HoverBus_A','HoverMotor_A','HoverDuty','HoverValid','HoverReached','HoverReBad','HoverPolarGapBad','HoverSolverBad','HoverForceBad','PeakRPM','Peak_N','Peak_W','PeakBus_A','PeakMotor_A','PeakDuty','PeakValid','PeakReached','PeakReBad','PeakPolarGapBad','PeakSolverBad','PeakForceBad','HoverPass','PeakPass','BothPass','Score'};
tab=array2table(rows,'VariableNames',v); tab.Airfoil=labels; tab.Stage=stages; tab.CandidateID=(1:height(tab))';
for j=1:12
    nm=sprintf('ChordOffset%d_mm',j); if j>6, nm=sprintf('TwistOffset%d_deg',j-6); end
    tab.(nm)=cellfun(@(g)g.delta(j),geoms(:));
end
[~,order]=sortrows([~logical(tab.BothPass),tab.Score],[1 2]); writetable(tab(order,:),fullfile(out,'candidate_rankings.csv'));
idx=order(1); g=geoms{idx}; pol=polars(rows(idx,1));
h=hoverPoints{idx}; q=peakPoints{idx};
% Search result must be valid at the reported operating points as well.
passH=screen(h,p,p.I_cont); passQ=screen(q,p,p.I_short);
if passH&&passQ, status='NUMERICAL SCREEN PASS ONLY'; else, status='NO SELECTED CANDIDATE PASSES BOTH SCREENS'; end
if ~any(tab.BothPass), status='NO CANDIDATE PASSES BOTH SCREENS'; end
r=unique([p.rh linspace(.2*p.R,p.R,9) linspace(p.rh,p.R,6)]); [c,b]=geometryAt(p,g,r);
writetable(table(r(:)/p.R,r(:)*1000,c(:)*1000,b(:),'VariableNames',{'r_over_R','Radius_mm','Chord_mm','BladeAngle_deg'}),fullfile(out,'blade_geometry.csv'));
kn=linspace(p.rh,p.R,6); [kc,kb]=geometryAt(p,g,kn);
writetable(table(kn(:)*1000,kc(:)*1000,kb(:),g.delta(1:6)',g.delta(7:12)','VariableNames',{'Radius_mm','Chord_mm','BladeAngle_deg','ChordOffset_mm','TwistOffset_deg'}),fullfile(out,'control_points.csv'));
writeSections(h,fullfile(out,'hover_sections.csv')); writeSections(q,fullfile(out,'peak_sections.csv'));
exportSections(root,out,pol,r,c,b);
% Sampled performance envelope. No interpolation across invalid points.
rpm=unique([linspace(2000,max(p.v3Voltages)*p.KV,121),h.rpm,q.rpm]); a=zeros(numel(rpm),15);
for i=1:numel(rpm)
    z=point(p,g,pol,p.kD,rpm(i));
    a(i,:)=[z.rpm,z.T,z.Tr,z.Q,z.Pe,z.Pshaft,z.Ibus,z.Im,z.duty,z.valid,electrical(z,p.I_cont),electrical(z,p.I_short),sum(~z.reOK),sum(~z.polarGapOK),sum(~z.solverOK)];
end
pt=array2table(a,'VariableNames',{'RPM','TotalThrust_N','RotorThrust_N','Torque_Nm','Electrical_W','Shaft_W','Bus_A','MotorEquivalent_A','Duty','ModelValid','WithinContinuousScreen','WithinShortScreen','ReBad','PolarGapBad','SolverBad'});
writetable(pt,fullfile(out,'performance_map.csv'));
% Vary battery voltage for fixed geometry/duct; motor demanded Vm=Duty*V.
volts=unique([p.v3Voltages p.V]); mass=nan(numel(volts),8);
for i=1:numel(volts)
    V=volts(i); bus=pt.Electrical_W/V; duty=pt.Duty*p.V/V;
    valid=logical(pt.ModelValid)&duty<=1;
    cont=valid&max(bus,pt.MotorEquivalent_A)<=p.I_cont;
    short=valid&max(bus,pt.MotorEquivalent_A)<=p.I_short;
    tc=maxOrNaN(pt.TotalThrust_N(cont)); ts=maxOrNaN(pt.TotalThrust_N(short));
    mc=p.rotors*tc/p.g; ms=p.rotors*ts/p.g;
    % Design mass requires continuous lift AND short-term TWR.
    if isnan(mc)||isnan(ms), design=NaN; else, design=min(mc,ms/p.TWR); end
    mass(i,:)=[V,tc,ts,mc,ms,ms/p.TWR,design,sum(cont)];
end
mt=array2table(mass,'VariableNames',{'Voltage_V','MaxContinuousSample_N','MaxShortSample_N','HoverMass_kg','ShortLiftMass_kg','ShortTWRMass_kg','CombinedScreenMass_kg','ContinuousValidSamples'});
writetable(mt,fullfile(out,'voltage_mass_sensitivity.csv'));
s=[]; for k=p.kSensitivity
    hh=targetPoint(p,g,pol,k,p.T_hover,h.rpm); qq=targetPoint(p,g,pol,k,p.T_peak,q.rpm);
    s(end+1,:)=[k,hh.T,hh.Ibus,hh.Im,hh.duty,hh.valid,hh.reached,qq.T,qq.Ibus,qq.Im,qq.duty,qq.valid,qq.reached]; %#ok<AGROW>
end
writetable(array2table(s,'VariableNames',{'DuctRatio','Hover_N','HoverBus_A','HoverMotor_A','HoverDuty','HoverValid','HoverReached','Peak_N','PeakBus_A','PeakMotor_A','PeakDuty','PeakValid','PeakReached'}),fullfile(out,'duct_sensitivity.csv'));
fid=fopen(fullfile(out,'summary.txt'),'w'); assert(fid>=0);
fprintf(fid,'%s\nEvaluated %d geometries; %d passed both screens (not flight validation).\nSelected candidate %d: %s / %d blades\n',status,height(tab),sum(tab.BothPass),idx,pol.name,g.B);
fprintf(fid,'Nominal voltage %.2f V; assumed duct ratio %.2f; provisional continuous screen %.1f A; short %.1f A\n',p.V,p.kD,p.I_cont,p.I_short);
fprintf(fid,'Hover target %.4f N: %.4f N at %.0f RPM; %.2f W; %.2f A bus, %.2f A equiv motor, duty %.4f; valid=%d reached=%d pass=%d\n',p.T_hover,h.T,h.rpm,h.Pe,h.Ibus,h.Im,h.duty,h.valid,h.reached,passH);
fprintf(fid,'Peak target %.4f N: %.4f N at %.0f RPM; %.2f W; %.2f A bus, %.2f A equiv motor, duty %.4f; valid=%d reached=%d pass=%d\n',p.T_peak,q.T,q.rpm,q.Pe,q.Ibus,q.Im,q.duty,q.valid,q.reached,passQ);
fprintf(fid,'Target acceptance: target <= computed thrust <= 1.003 * target. Geometry bounds are preliminary study limits.\n');
fprintf(fid,'Local search; no global optimum guarantee. XFOIL, motor, duct and thermal/structural assumptions unvalidated. CAD study only.\n');
fprintf(fid,'NaN mass means no valid sample meeting that screen; NOT zero thrust. Sample maxima are not certified limits.\n'); fclose(fid);
% Figures: separate theoretical, short and continuous feasibility.
f1=figure('Name','V3 geometry','Color','w'); subplot(2,1,1); plot(r/p.R,c*1000,'o-',kn/p.R,kc*1000,'s'); grid on; ylabel('Chord [mm]'); title([pol.name ' | ' status],'Interpreter','none'); subplot(2,1,2); plot(r/p.R,b,'o-',kn/p.R,kb,'s'); grid on; xlabel('r/R'); ylabel('Blade angle [deg]');
f2=figure('Name','V3 reachable performance','Color','w');
for j=1:2
    subplot(2,1,j); if j==1, y=pt.TotalThrust_N; else, y=max(pt.Bus_A,pt.MotorEquivalent_A); end
    y(~logical(pt.ModelValid))=NaN; ys=y; ys(~logical(pt.WithinShortScreen))=NaN; yc=y; yc(~logical(pt.WithinContinuousScreen))=NaN;
    plot(rpm,y,'--','Color',[.6 .6 .6],'DisplayName','Aerodynamic model only'); hold on;
    plot(rpm,ys,'b.-','DisplayName','Short electrical screen'); plot(rpm,yc,'g.-','DisplayName','Provisional continuous screen'); grid on;
    if j==1, ylabel('Single duct thrust [N]'); yline(p.T_hover,':','Hover','HandleVisibility','off'); yline(p.T_peak,':','Peak','HandleVisibility','off'); else, ylabel('Max of bus/equiv current [A]'); yline(p.I_cont,':','HandleVisibility','off'); yline(p.I_short,':','HandleVisibility','off'); xlabel('RPM'); end
    legend('Location','best');
end
f3=figure('Name','V3 voltage / mass','Color','w'); plot(mt.Voltage_V,mt.HoverMass_kg,'o-',mt.Voltage_V,mt.ShortTWRMass_kg,'s-',mt.Voltage_V,mt.CombinedScreenMass_kg,'d-'); hold on; yline(p.mass,':'); grid on; xlabel('Loaded bus voltage [V]'); ylabel('Mass [kg]'); legend('Continuous screen','Short TWR screen','Combined screen','Target','Location','best');
if p.savePlots, saveas(f1,fullfile(out,'geometry.png')); saveas(f2,fullfile(out,'performance.png')); saveas(f3,fullfile(out,'voltage_mass.png')); end
preview3D(out,g.B,p.savePlots);
type(fullfile(out,'summary.txt')); fprintf('V3 results: %s\n',out);
    function ni=add(g,f,guess,stage)
        hh=targetPoint(p,g,polars(f),p.kD,p.T_hover,guess);
        qq=targetPoint(p,g,polars(f),p.kD,p.T_peak,hh.rpm*sqrt(p.T_peak/p.T_hover));
        ph=screen(hh,p,p.I_cont); pq=screen(qq,p,p.I_short);
        score=cost(hh,p.T_hover,p.I_cont)+cost(qq,p.T_peak,p.I_short)+hh.Pe/1000;
        if ph&&pq, score=hh.Pe/1000; end
        if ~isfinite(score), score=1e12; end
        rows(end+1,:)=[f,g.B,g.c,g.n,g.a,hh.rpm,hh.T,hh.Pe,hh.Ibus,hh.Im,hh.duty,hh.valid,hh.reached,sum(~hh.reOK),sum(~hh.polarGapOK),sum(~hh.solverOK),sum(~hh.forceOK),qq.rpm,qq.T,qq.Pe,qq.Ibus,qq.Im,qq.duty,qq.valid,qq.reached,sum(~qq.reOK),sum(~qq.polarGapOK),sum(~qq.solverOK),sum(~qq.forceOK),ph,pq,ph&&pq,score];
        geoms{end+1}=g; labels{end+1,1}=polars(f).name; stages{end+1,1}=stage;
        hoverPoints{end+1}=hh; peakPoints{end+1}=qq; ni=size(rows,1);
    end
end
function yes=better(a,b)
yes=(a(end-1)>b(end-1)) || (a(end-1)==b(end-1)&&a(end)<b(end));
end
function s=cost(z,T,I)
% Dimensionless penalties: prioritize valid roots and target attainment, then constraints.
s=100*(~z.valid)+20*mean(~z.localOK)+100*abs(z.T/T-1) ...
    +15*max(0,z.duty-1)+15*max(0,max(z.Ibus,z.Im)/I-1);
end
function yes=electrical(z,I)
yes=z.valid&&isfinite(z.duty)&&z.duty<=1&&max(z.Ibus,z.Im)<=I;
end
function yes=screen(z,p,I) %#ok<INUSD>
yes=z.reached&&electrical(z,I);
end
function v=maxOrNaN(x)
if isempty(x), v=NaN; else, v=max(x); end
end
function writeSections(z,file)
writetable(table(z.r(:)*1000,z.Re(:),z.alpha(:),z.phi(:),z.CL(:),z.CD(:),z.F(:),z.localOK(:),z.reOK(:),z.polarGapOK(:),z.solverOK(:),z.forceOK(:),'VariableNames',{'Radius_mm','Re','Alpha_deg','Inflow_deg','CL','CD','LossFactor','LocalOK','ReOK','PolarGapOK','SolverOK','ForceOK'}),file);
end
function preview3D(out,B,savePlots)
files=dir(fullfile(out,'CAD_Sections','section_*.csv')); if isempty(files), return; end
X=[]; Y=[]; Z=[];
for i=1:numel(files)
    t=readtable(fullfile(files(i).folder,files(i).name));
    X(:,i)=t.Radial_X_mm; Y(:,i)=t.Tangential_Y_mm; Z(:,i)=t.Axial_Z_mm;
end
f=figure('Name','V3 CAD study only','Color','w'); hold on;
for k=0:B-1
    a=2*pi*k/B; surf(X*cos(a)-Y*sin(a),X*sin(a)+Y*cos(a),Z,'FaceColor',[.32 .55 .7],'EdgeColor','none');
end
axis equal; grid on; view(35,25); xlabel('X [mm]'); ylabel('Y [mm]'); zlabel('Z [mm]'); title('Aerodynamic surface only - no hub / structural verification'); camlight; lighting gouraud;
if savePlots, saveas(f,fullfile(out,'blade_3d.png')); end
end

function g=makeGeom(p,B,c,n,a)
g.B=B; g.c=c; g.n=n; g.a=a; g.delta=zeros(1,12);
end
function [c,b]=geometryAt(p,g,r)
x=r/p.R; c=g.c*interp1([p.rh/p.R .30 .45 .60 .75 .90 1],[.020 .027 .028 .025 .020 .013 .006],x,'pchip');
vi=sqrt(p.kD*p.T_hover/(2*p.rho*pi*(p.R^2-p.rh^2)));
b=atan2d(vi,g.n*2*pi/60*r)+g.a;
kn=linspace(p.rh/p.R,1,6);
c=c+interp1(kn,g.delta(1:6),x,'pchip')/1000;
b=b+interp1(kn,g.delta(7:12),x,'pchip');
end
function good=geometryOK(p,g)
r=linspace(p.rh,p.R,100); [c,b]=geometryAt(p,g,r);
sol=g.B*c./(2*pi*r);
good=all(isfinite(c)&isfinite(b)&c>=.005&c<=.045&b>=3&b<=48&sol<=.90) ...
    && all(abs(diff(c)./diff(r))<=1.8) && all(abs(diff(b)./diff(r))<=2500);
end
function z=targetPoint(p,g,pol,k,T,guess)
% Search near a known RPM, not blindly assume the entire polar range is valid.
% Invalid trial points can guide RPM search but are never accepted as valid.
if ~isfinite(guess), guess=.8*p.rpmMax; end
Tsolve=1.001*T; rpm=max(p.rpmMin,min(p.rpmMax,guess)); best=[]; bestErr=Inf;
for j=1:9
    z=point(p,g,pol,k,rpm);
    err=abs(z.T-Tsolve)/T;
    if isfinite(err) && (isempty(best) || err+2*(~z.valid)<bestErr)
        best=z; bestErr=err+2*(~z.valid);
    end
    if z.valid && z.T>=T && z.T<=1.003*T, best=z; break; end
    if ~isfinite(z.T) || z.T<=0, break; end
    next=max(p.rpmMin,min(p.rpmMax,rpm*sqrt(Tsolve/z.T)));
    if abs(next-rpm)<.2, break; end
    rpm=next;
end
if ~isempty(best), z=best; end
z.reached=isfinite(z.T)&&z.T>=T&&z.T<=1.003*T;
end
function z=point(p,g,pol,k,rpm)
% Midpoint annuli. Duct idealization: Tsys=k*Trot; dTrot=4*pi*rho*F*r*vi^2/k^2 dr.
% Swirl uses open-rotor angular momentum approximation; duct effects unresolved.
dr=(p.R-p.rh)/p.sections; r=p.rh+((1:p.sections)-0.5)*dr;
[c,b]=geometryAt(p,g,r); U=rpm*2*pi/60*r;
lo=0.05+zeros(size(r)); hi=75+zeros(size(r));
[fl,~,~,~,~,~,~,~]=residual(lo,p,g,pol,k,r,c,b,U);
[fh,~,~,~,~,~,~,~]=residual(hi,p,g,pol,k,r,c,b,U);
bracket=fl>=0 & fh<=0;
for i=1:22
    phi=(lo+hi)/2; f=residual(phi,p,g,pol,k,r,c,b,U);
    mask=f>0; lo(mask)=phi(mask); hi(~mask)=phi(~mask);
end
phi=(lo+hi)/2;
[f,cl,cd,Re,W,F,ok,Ct]=residual(phi,p,g,pol,k,r,c,b,U);
Cn=cl.*cosd(phi)-cd.*sind(phi);
dT=0.5*p.rho*g.B*W.^2.*c.*Cn*dr;
dQ=0.5*p.rho*g.B*W.^2.*c.*Ct.*r*dr;
Tr=sum(dT); Q=sum(dQ); omega=rpm*2*pi/60;
Im=max(0,Q/p.Kt+p.I0); Vm=rpm/p.KV+p.Rm*Im; duty=Vm/p.V;
Pe=Vm*Im/p.etaESC; Ibus=Pe/p.V;
reOK=Re>=min(pol.Re) & Re<=max(pol.Re);
polarGapOK=ok | ~reOK; % within Re range: alpha coverage or Re grid gap failure
solverOK=bracket & abs(f)<1e-4; forceOK=Cn>0 & Ct>=0;
localOK=ok & solverOK & forceOK;
z=struct('rpm',rpm,'T',k*Tr,'Tr',Tr,'Q',Q,'Pshaft',Q*omega,'Pe',Pe,'Ibus',Ibus,'Im',Im,'duty',duty,'valid',all(localOK)&&isfinite(Pe)&&Q>0,'r',r,'Re',Re,'alpha',b-phi,'phi',phi,'CL',cl,'CD',cd,'F',F,'localOK',localOK,'reOK',reOK,'polarGapOK',polarGapOK,'solverOK',solverOK,'forceOK',forceOK);
end
function [f,cl,cd,Re,W,F,ok,Ct]=residual(phi,p,g,pol,k,r,c,b,U)
% Solve for inflow angle using blade and annular axial momentum balance.
% Swirl: vt/vi=(Ct/Cn)/k^2. Iterate Re and relative velocity.
s= sind(phi); co=cosd(phi); alpha=b-phi; W=U./max(co,0.1);
for j=1:5
    Re=p.rho*W.*c/p.mu; [cl,cd,ok]=evalPolar(pol,alpha,Re);
    Cn=cl.*co-cd.*s; Ct=cl.*s+cd.*co;
    ratio=max(0,min(3,Ct./max(Cn,0.05)/k^2));
    W=U./(co+ratio.*s);
end
Re=p.rho*W.*c/p.mu; [cl,cd,ok]=evalPolar(pol,alpha,Re);
Cn=cl.*co-cd.*s; Ct=cl.*s+cd.*co;
% Open-rotor Prandtl loss used as conservative surrogate in all scenarios.
Ftip=2/pi*acos(exp(-g.B/2*(p.R-r)./(r.*max(s,1e-5))));
Froot=2/pi*acos(exp(-g.B/2*(r-p.rh)./(p.rh*max(s,1e-5))));
F=max(0.05,Ftip.*Froot);
f=g.B*c./(2*pi*r).*Cn-4*F.*s.^2/k^2;
end

function polars=loadPolars(p,root)
polars=struct('name',{},'source',{},'Re',{},'data',{});
for i=1:numel(p.airfoilNames)
    name=p.airfoilNames{i}; data={}; re=[];
    for R=p.ReGrid
        path=fullfile(root,'Airfoil_Data',sprintf('%s_Re%d.txt',name,R));
        if exist(path,'file')
            d=Read_Xfoil_Polar(path);
            if size(d,1)>=8, data{end+1}=d; re(end+1)=R; end %#ok<AGROW>
        end
    end
    if numel(re)>=2
        polars(end+1)=struct('name',name,'source','XFOIL_UNVALIDATED','Re',re,'data',{data}); %#ok<AGROW>
    elseif strcmp(name,'NACA4412') && p.useSurrogate
        polars(end+1)=struct('name',name,'source','SYNTHETIC_DEMO_NOT_XFOIL','Re',[],'data',{{}}); %#ok<AGROW>
    else
        fprintf('Skipping %s: insufficient polar files.\n',name);
    end
end
end
function [cl,cd,ok]=evalPolar(pol,a,re)
if strcmp(pol.source,'SYNTHETIC_DEMO_NOT_XFOIL')
    % Artificial attached-flow model for software testing; not measured or XFOIL.
    aa=max(-10,min(18,a)); cl0=0.10*(aa+3.5);
    cl=max(-0.8,min(1.15,cl0)); cl=cl.*max(0.5,1-0.06*max(aa-9,0));
    cd=0.012*(1e5./max(3e4,min(3e5,re))).^0.35+0.018*cl.^2+0.008*max(aa-9,0).^1.5;
    ok=a>=-6 & a<=10 & re>=3e4 & re<=3e5;
    return;
end
% Interpolate alpha and log(Re). Internal clamping is for numerical bracketing
% only; any final station outside measured bounds or across a gap is INVALID.
cl=zeros(size(a)); cd=cl; ok=false(size(a)); L=log(pol.Re); nr=numel(L);
for j=1:nr-1
    mask= (re>=pol.Re(j) & re<pol.Re(j+1));
    if j==1, mask=mask | re<pol.Re(1); end
    if j==nr-1, mask=mask | re>=pol.Re(end); end
    if ~any(mask), continue; end
    aa=a(mask); rr=re(mask); [c1,d1,o1]=alphaInterp(pol.data{j},aa); [c2,d2,o2]=alphaInterp(pol.data{j+1},aa);
    t=max(0,min(1,(log(max(rr,1))-L(j))/(L(j+1)-L(j))));
    cl(mask)=(1-t).*c1+t.*c2; cd(mask)=(1-t).*d1+t.*d2;
    ok(mask)=((o1 & (o2|t<1e-9)) | (o2 & t>1-1e-9)) & rr>=pol.Re(1) & rr<=pol.Re(end) & pol.Re(j+1)/pol.Re(j)<=2.01;
end
end
function [cl,cd,ok]=alphaInterp(d,a)
x=d(:,1); ac=max(x(1),min(x(end),a));
cl=interp1(x,d(:,2),ac,'linear'); cd=max(1e-5,interp1(x,d(:,3),ac,'linear'));
% Refuse interpolation over unconverged alpha gaps exceeding 1 degree.
left=interp1(x,x,ac,'previous'); right=interp1(x,x,ac,'next');
ok=a>=x(1) & a<=x(end) & right-left<=1.0001;
end
function exportSections(root,out,pol,r,c,b)
dirpath=fullfile(out,'CAD_Sections'); if ~exist(dirpath,'dir'), mkdir(dirpath); end
% Remove old station exports so failed runs do not leave misleading files.
old=dir(fullfile(dirpath,'section_*.csv')); for j=1:numel(old), delete(fullfile(dirpath,old(j).name)); end
if strcmp(pol.name,'NACA4412')
    x=(1-cos(linspace(0,pi,81)))/2; m=.04; pp=.4; t=.12;
    yc=zeros(size(x)); dy=yc; q=x<pp;
    yc(q)=m/pp^2*(2*pp*x(q)-x(q).^2); dy(q)=2*m/pp^2*(pp-x(q));
    yc(~q)=m/(1-pp)^2*((1-2*pp)+2*pp*x(~q)-x(~q).^2); dy(~q)=2*m/(1-pp)^2*(pp-x(~q));
    yt=5*t*(.2969*sqrt(x)-.126*x-.3516*x.^2+.2843*x.^3-.1036*x.^4); th=atan(dy);
    xu=x-yt.*sin(th); yu=yc+yt.*cos(th); xl=x+yt.*sin(th); yl=yc-yt.*cos(th);
    xy=[flipud([xu(:),yu(:)]);xl(2:end)',yl(2:end)'];
else
    file=fullfile(root,'Airfoil_Data',[pol.name '.dat']);
    if ~exist(file,'file'), warning('No coordinate file for selected airfoil. Geometry table only.'); return; end
    xy=readCoordinates(file);
    if size(xy,1)<20, warning('Invalid Selig-format coordinate file. Geometry table only.'); return; end
end
% Local coordinates: x radial, y tangential LE->TE, z axial; rotation +beta
% about radial axis around quarter chord. CAD study ONLY; no root solid.
for i=1:numel(r)
    y=(xy(:,1)-.25)*c(i); z=xy(:,2)*c(i);
    Y=y*cosd(b(i))-z*sind(b(i)); Z=y*sind(b(i))+z*cosd(b(i));
    xyz=table(repmat(r(i)*1000,size(y)),Y*1000,Z*1000,'VariableNames',{'Radial_X_mm','Tangential_Y_mm','Axial_Z_mm'});
    writetable(xyz,fullfile(dirpath,sprintf('section_%02d.csv',i)));
end
end
function xy=readCoordinates(file)
fid=fopen(file,'r'); assert(fid>=0); closeFile=onCleanup(@()fclose(fid)); %#ok<NASGU>
xy=[]; while ~feof(fid), line=fgetl(fid); if ~ischar(line), break; end; d=sscanf(line,'%f'); if numel(d)==2 && d(1)>=-.1 && d(1)<=1.1 && abs(d(2))<.5, xy(end+1,:)=d'; end; end %#ok<AGROW>
end
