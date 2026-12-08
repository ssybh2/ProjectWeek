function Propeller_Design(p,root,out)
% Screening only: annular hover BEM, approximate duct and motor models.
% No CFD, thermal model, structural assessment or flight approval.
assert(p.rh>0 && p.rh<p.R && p.kD>=1 && p.kD<=2);
polars=loadPolars(p,root); if isempty(polars), error('No usable polar data. Run Run_XFOIL or enable surrogate.'); end
names={}; rows=[]; geoms={};
for f=1:numel(polars)
    pol=polars(f); fprintf('Screening %s (%s) ...\n',pol.name,pol.source);
    for B=p.blades
        for c=p.chordScale
            for n=p.designRPM
                for a=p.alphaDesign
                    geom=makeGeom(p,B,c,n,a);
                    h=targetPoint(p,geom,pol,p.kD,p.T_hover);
                    q=targetPoint(p,geom,pol,p.kD,p.T_peak);
                    passH=h.reached && h.valid && h.duty<=1 && max(h.Ibus,h.Im)<=p.I_cont;
                    passQ=q.reached && q.valid && q.duty<=1 && max(q.Ibus,q.Im)<=p.I_short;
                    % If no candidate passes, rank by explicitly penalized shortfall.
                    penalty=1000*(~h.reached)+1000*(~q.reached)+500*(~h.valid)+500*(~q.valid)...
                        +400*(max(0,h.duty-1)+max(0,q.duty-1))...
                        +30*max(0,max(h.Ibus,h.Im)-p.I_cont)+30*max(0,max(q.Ibus,q.Im)-p.I_short);
                    score=h.Pe+penalty;
                    rows(end+1,:)=[f B c n a h.rpm h.T h.Q h.Pe h.Ibus h.Im h.duty h.valid q.rpm q.T q.Pe q.Ibus q.Im q.duty q.valid passH passQ score]; %#ok<AGROW>
                    names{end+1,1}=pol.name; geoms{end+1}=geom; %#ok<AGROW>
                end
            end
        end
    end
end
v={'PolarIndex','Blades','ChordScale','DesignRPM','DesignAlpha_deg','HoverRPM','HoverTotal_N','HoverTorque_Nm','HoverElectrical_W','HoverBus_A','HoverMotorEquivalent_A','HoverDuty','HoverPolarAndSolverOK','PeakRPM','PeakTotal_N','PeakElectrical_W','PeakBus_A','PeakMotorEquivalent_A','PeakDuty','PeakPolarAndSolverOK','HoverScreenPass','PeakScreenPass','Score'};
tab=array2table(rows,'VariableNames',v); tab.Airfoil=names;
source={polars.source}; tab.PolarSource=reshape(source(tab.PolarIndex),[],1);
pass=logical(tab.HoverScreenPass & tab.PeakScreenPass);
[~,order]=sortrows([~pass,tab.Score],[1 2]); tab=tab(order,:); writetable(tab,fullfile(out,'candidate_rankings.csv'));
idx=order(1); geom=geoms{idx}; pol=polars(rows(idx,1));
h=targetPoint(p,geom,pol,p.kD,p.T_hover); q=targetPoint(p,geom,pol,p.kD,p.T_peak);
if pass(idx), status='NUMERICAL SCREEN PASS ONLY'; else, status='NO CANDIDATE PASSES BOTH SCREENS'; end
fprintf('\n%s\nBest-ranked geometry: %s / %d blades / scale %.2f\n',status,pol.name,geom.B,rows(idx,3));
fprintf('Hover requested %.3f N; computed %.3f N at %.0f RPM, %.2f A bus, %.2f A equiv motor, duty %.2f\n',p.T_hover,h.T,h.rpm,h.Ibus,h.Im,h.duty);
fprintf('Peak requested %.3f N; computed %.3f N at %.0f RPM, %.2f A bus, %.2f A equiv motor, duty %.2f\n',p.T_peak,q.T,q.rpm,q.Ibus,q.Im,q.duty);
% Fixed selected geometry: compare duct assumptions, not re-optimization.
s=[]; for k=p.kSensitivity
    hh=targetPoint(p,geom,pol,k,p.T_hover); qq=targetPoint(p,geom,pol,k,p.T_peak);
    s(end+1,:)=[k hh.rpm hh.T hh.Pe hh.Ibus hh.Im hh.duty hh.valid hh.reached qq.rpm qq.T qq.Pe qq.Ibus qq.Im qq.duty qq.valid qq.reached]; %#ok<AGROW>
end
st=array2table(s,'VariableNames',{'DuctRatio','HoverRPM','Hover_N','Hover_W','HoverBus_A','HoverMotor_A','HoverDuty','HoverValid','HoverReached','PeakRPM','Peak_N','Peak_W','PeakBus_A','PeakMotor_A','PeakDuty','PeakValid','PeakReached'});
writetable(st,fullfile(out,'duct_sensitivity.csv'));
% RPM sweep: mark infeasible points, do not silently clamp voltage/current.
rpm=linspace(2000,p.rpmMax,35); sweep=zeros(numel(rpm),11);
for i=1:numel(rpm)
    z=point(p,geom,pol,p.kD,rpm(i));
    sweep(i,:)=[z.rpm z.T z.Tr z.Q z.Pe z.Pshaft z.Ibus z.Im z.duty z.valid z.valid && z.duty<=1 && max(z.Ibus,z.Im)<=p.I_short];
end
pt=array2table(sweep,'VariableNames',{'RPM','TotalThrust_N','RotorThrust_N','Torque_Nm','Electrical_W','Shaft_W','Bus_A','MotorEquivalent_A','Duty','ModelValid','WithinShortElectricalScreen'});
writetable(pt,fullfile(out,'performance_map.csv'));
% Geometry at CAD stations; use a small finite tip chord, not a zero area.
r=unique([p.rh linspace(0.2*p.R,p.R,9)]); [c,b]=geometryAt(p,geom,r);
geo=table(r(:)/p.R,r(:)*1000,c(:)*1000,b(:),'VariableNames',{'r_over_R','Radius_mm','Chord_mm','BladeAngle_deg'});
writetable(geo,fullfile(out,'blade_geometry.csv'));
writetable(table(h.r(:)*1000,h.Re(:),h.alpha(:),h.phi(:),h.CL(:),h.CD(:),h.F(:),h.localOK(:),'VariableNames',{'Radius_mm','Re','Alpha_deg','Inflow_deg','CL','CD','LossFactor','LocalOK'}),fullfile(out,'hover_sections.csv'));
exportSections(root,out,pol,r,c,b);
fid=fopen(fullfile(out,'summary.txt'),'w'); assert(fid>=0);
fprintf(fid,'%s\nPolar: %s (%s)\nDuct ratio: %.2f (assumed)\nVoltage: %.2f V (assumed loaded bus)\n',status,pol.name,pol.source,p.kD,p.V);
fprintf(fid,'Hover: %.3f/%.3f N, %.0f rpm, %.2f W, %.2f A bus, %.2f A motor eq, duty %.3f, model valid=%d\n',h.T,p.T_hover,h.rpm,h.Pe,h.Ibus,h.Im,h.duty,h.valid);
fprintf(fid,'Peak: %.3f/%.3f N, %.0f rpm, %.2f W, %.2f A bus, %.2f A motor eq, duty %.3f, model valid=%d\n',q.T,p.T_peak,q.rpm,q.Pe,q.Ibus,q.Im,q.duty,q.valid);
fprintf(fid,'No thermal or structural verification. Geometry is for CAD study ONLY, not fabrication or flight.\n'); fclose(fid);
% Figures; invalid RPM points remain in CSV, not connected in plot.
f1=figure('Name','Blade geometry','Color','w'); subplot(2,1,1); plot(r/p.R,c*1000,'o-','LineWidth',1.5); grid on; ylabel('Chord [mm]'); title([pol.name ' | ' status],'Interpreter','none'); subplot(2,1,2); plot(r/p.R,b,'o-','LineWidth',1.5); grid on; xlabel('r/R'); ylabel('Blade angle [deg]');
f2=figure('Name','Performance map','Color','w'); ok=logical(pt.ModelValid); y=pt.TotalThrust_N; y(~ok)=NaN; z=pt.Bus_A; z(~ok)=NaN;
subplot(2,1,1); plot(rpm,y,'LineWidth',1.5); hold on; yline(p.T_hover,'--'); yline(p.T_peak,':'); grid on; ylabel('Total thrust [N]'); title(sprintf('Assumed duct ratio %.2f | %s',p.kD,pol.source),'Interpreter','none');
subplot(2,1,2); plot(rpm,z,'LineWidth',1.5); hold on; yline(p.I_cont,'--'); yline(p.I_short,':'); grid on; xlabel('RPM'); ylabel('Bus current [A]');
f3=figure('Name','Airfoil polars','Color','w'); a=linspace(-4,12,100); R=1e5+zeros(size(a));
for j=1:numel(polars), [cl,cd,ok]=evalPolar(polars(j),a,R); cl(~ok)=NaN; cd(~ok)=NaN; subplot(1,3,1); hold on; plot(a,cl,'DisplayName',[polars(j).name ' ' polars(j).source]); subplot(1,3,2); hold on; plot(a,cd); subplot(1,3,3); hold on; plot(a,cl./cd); end
subplot(1,3,1); grid on; xlabel('alpha [deg]'); ylabel('CL'); legend('Location','best','Interpreter','none'); subplot(1,3,2); grid on; xlabel('alpha [deg]'); ylabel('CD'); subplot(1,3,3); grid on; xlabel('alpha [deg]'); ylabel('CL/CD');
if p.savePlots, saveas(f1,fullfile(out,'geometry.png')); saveas(f2,fullfile(out,'performance.png')); saveas(f3,fullfile(out,'polars.png')); end
fprintf('Results: %s\n',out);
end

function geom=makeGeom(p,B,c,n,a)
geom.B=B; geom.c=c; geom.n=n; geom.a=a;
end
function [c,b]=geometryAt(p,g,r)
x=r/p.R; c=g.c*interp1([p.rh/p.R .30 .45 .60 .75 .90 1],[.020 .027 .028 .025 .020 .013 .006],x,'pchip');
% Scale approximate hover velocity with duct assumption; actual inflow solved below.
vi=sqrt(p.kD*p.T_hover/(2*p.rho*pi*(p.R^2-p.rh^2)));
b=atan2d(vi,g.n*2*pi/60*r)+g.a;
end
function z=targetPoint(p,g,pol,k,T)
lo=p.rpmMin; hi=p.rpmMax; z=point(p,g,pol,k,hi);
if z.T<T, z.reached=false; return; end
for i=1:13
    mid=(lo+hi)/2; z=point(p,g,pol,k,mid);
    if z.T<T, lo=mid; else, hi=mid; end
end
z=point(p,g,pol,k,hi); z.reached=abs(z.T-T)<0.02*T;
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
localOK=ok & bracket & abs(f)<1e-4 & Cn>0 & Ct>=0;
z=struct('rpm',rpm,'T',k*Tr,'Tr',Tr,'Q',Q,'Pshaft',Q*omega,'Pe',Pe,'Ibus',Ibus,'Im',Im,'duty',duty,'valid',all(localOK)&&isfinite(Pe)&&Q>0,'r',r,'Re',Re,'alpha',b-phi,'phi',phi,'CL',cl,'CD',cd,'F',F,'localOK',localOK);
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
