function d=Read_Xfoil_Polar(path)
% Read XFOIL's standard alpha CL CD CDp CM ... table after dashed header.
fid=fopen(path,'r'); if fid<0, error('Cannot open %s',path); end
cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
d=[]; started=false;
while ~feof(fid)
    s=fgetl(fid); if ~ischar(s), break; end
    if ~started, if ~isempty(regexp(s,'^\s*-{3,}\s+-{3,}','once')), started=true; end; continue; end
    v=sscanf(s,'%f');
    if numel(v)>=5 && all(isfinite(v(1:3))) && v(3)>0, d(end+1,:)=v(1:3)'; end %#ok<AGROW>
end
if ~isempty(d), [~,ix]=unique(d(:,1)); d=d(ix,:); end
end
