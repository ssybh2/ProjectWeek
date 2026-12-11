function rebuild_sections()
% Recover archived aerodynamic sections only; no hub, no structural changes.
root=fileparts(mfilename('fullpath'));
g=readtable(fullfile(root,'blade_geometry.csv'));
a=readtable(fullfile(root,'normalized_section.csv'));
assert(height(g)==81 && height(a)==201);
out=fullfile(root,'CAD_Sections_rebuilt');
if ~isfolder(out), mkdir(out); end
D=0;
for i=1:height(g)
 c=g.Chord_mm(i); b=g.BladeAngle_deg(i);
 y=(a.x_over_c-.25)*c; z=a.y_over_c*c;
 X=repmat(g.Radius_mm(i),height(a),1);
 Y=y*cosd(b)-z*sind(b); Z=y*sind(b)+z*cosd(b);
 D=max(D,2*max(hypot(X,Y)));
 t=table(X,Y,Z,'VariableNames',{'Radial_X_mm','Tangential_Y_mm','Axial_Z_mm'});
 writetable(t,fullfile(out,sprintf('section_%03d.csv',i)));
end
fprintf('Rebuilt %d sections; sampled rotating envelope %.6f mm.\n',height(g),D);
end
