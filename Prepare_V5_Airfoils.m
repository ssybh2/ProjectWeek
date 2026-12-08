function Prepare_V5_Airfoils(xfoilExe,dataRoot,force)
% Load bundled UIUC mirror coordinates and produce fresh, comparable XFOIL polars.
% Run offline on a machine with XFOIL installed.
root=fileparts(mfilename('fullpath'));
if nargin<1||isempty(xfoilExe), xfoilExe='xfoil'; end
if nargin<2||isempty(dataRoot), dataRoot=fullfile(root,'V5_data'); end
if nargin<3, force=false; end
if isfile(xfoilExe), [ok,a]=fileattrib(xfoilExe); assert(ok); xfoilExe=a.Name; end
if ~isfolder(dataRoot), mkdir(dataRoot); end
[ok,a]=fileattrib(dataRoot); assert(ok); dataRoot=a.Name;
folder=fullfile(dataRoot,'Airfoil_Data'); if ~isfolder(folder), mkdir(folder); end
rawFolder=fullfile(dataRoot,'UIUC_original'); if ~isfolder(rawFolder), mkdir(rawFolder); end
[names,re,~]=V5_AirfoilCatalog();
% Offline, provenance-tracked UIUC coordinate snapshot from AeroSandbox.
bundle=jsondecode(fileread(fullfile(root,'V5_UIUC_coordinates.json')));
records=bundle.records;
assert(numel(records)==numel(names),'Incomplete bundled coordinate catalog.');
sources=cell(numel(names),1); upstream=sources; blob=sources;
for i=1:numel(names)
    name=names{i}; raw=fullfile(rawFolder,[name '.dat']);
    k=find(strcmp({records.name},name));
    assert(isscalar(k),'Missing or duplicated bundled coordinate: %s',name);
    entry=records(k);
    sources{i}=entry.source; upstream{i}=entry.upstream; blob{i}=entry.blob_sha;
    % Always use the same geometry snapshot, invalidating polars if changed.
    data=entry.raw;
    oldData='';
    if isfile(raw), oldData=fileread(raw); end
    if ~strcmp(strrep(oldData,char(13),''),strrep(data,char(13),''))
        for R=re
            stale=fullfile(folder,sprintf('%s_Re%d.txt',name,R));
            if isfile(stale), delete(stale); end
        end
        fid=fopen(raw,'wb'); assert(fid>=0,'Cannot write %s',raw);
        fwrite(fid,unicode2native(data,'UTF-8'),'uint8'); fclose(fid);
    end
    fprintf('Using bundled UIUC coordinates: %s (%d points)\n',name,entry.points);
    % UIUC individual files can use either Selig or Lednicer format.
    % Lednicer lists upper/lower counts followed by LE-to-TE surfaces.
    lines=regexp(fileread(raw),'\r\n|\n|\r','split'); xy=zeros(0,2); counts=[];
    for j=2:numel(lines)
        ss=strtrim(regexprep(lines{j},'#.*$','')); v=sscanf(ss,'%f');
        if isempty(xy)&&isempty(counts)&&numel(v)==2&&all(v>=10)&&all(v==round(v))
            counts=v(:)'; continue
        end
        if numel(v)==2 && all(isfinite(v)) && v(1)>=-.1 && v(1)<=1.1 && abs(v(2))<.5
            xy(end+1,:)=v(:)'; %#ok<AGROW>
        end
    end
    if ~isempty(counts)
        assert(sum(counts)==size(xy,1),'Lednicer coordinate count mismatch for %s',name);
        upper=xy(1:counts(1),:); lower=xy(counts(1)+1:end,:);
        if upper(1,1)>upper(end,1), upper=flipud(upper); end
        if lower(1,1)>lower(end,1), lower=flipud(lower); end
        assert(upper(1,1)<.05&&lower(1,1)<.05&&upper(end,1)>.85&&lower(end,1)>.85,'Unexpected Lednicer order: %s',name);
        upper=flipud(upper);
        if norm(upper(end,:)-lower(1,:))<1e-8, lower=lower(2:end,:); end
        xy=[upper;lower];
    end
    assert(size(xy,1)>=20,'Too few coordinate points for %s',name);
    [~,le]=min(xy(:,1));
    assert(xy(1,1)>.85 && xy(end,1)>.85 && le>2 && le<size(xy,1)-1 && min(xy(:,1))<.05, ...
        'Invalid coordinate order for %s. Inspect original file %s.',name,raw);
    fid=fopen(fullfile(folder,[name '.dat']),'wt'); assert(fid>=0);
    fprintf(fid,'%s\n',name); fprintf(fid,'%.8f %.8f\n',xy'); fclose(fid);
end
writetable(table(names(:),sources,upstream,blob,'VariableNames',{'Airfoil','MirrorSourceURL','UIUCUpstreamURL','MirrorBlobSHA'}),fullfile(dataRoot,'coordinate_sources.csv'));
old=pwd; cleanup=onCleanup(@()cd(old)); cd(folder);
missing={}; rows={};
for i=1:numel(names)
    name=names{i};
    for R=re
        stem=sprintf('%s_Re%d',name,R); dst=[stem '.txt'];
        d=[];
        if isfile(dst)&&~force
            d=readV5Polar(dst);
        end
        if size(d,1)<8||force
            d=[];
            for direction=1:2
                tmp=sprintf('%s_%d.tmp',stem,direction);
                inp=sprintf('%s_%d.inp',stem,direction);
                log=sprintf('%s_%d.log',stem,direction);
                if isfile(tmp), delete(tmp); end
                if direction==1, sweep='ASEQ 0 15 0.5'; else, sweep='ASEQ 0 -8 -0.5'; end
                fid=fopen(inp,'wt'); assert(fid>=0);
                fprintf(fid,'PLOP\nG\n\nLOAD %s.dat\nPANE\nOPER\nVISC %d\nITER 300\nPACC\n%s\n\n%s\nPACC\n\nQUIT\n',name,R,tmp,sweep); fclose(fid);
                [status,msg]=system(sprintf('"%s" < "%s" > "%s" 2>&1',xfoilExe,inp,log));
                if status~=0, warning('XFOIL exit %d for %s: %s (see %s)',status,stem,msg,log); end
                if isfile(tmp), d=[d;readV5Polar(tmp)]; end %#ok<AGROW>
            end
            if ~isempty(d), [~,ix]=unique(d(:,1)); d=d(ix,:); end
            if size(d,1)>=8
                fid=fopen([dst '.new'],'wt'); assert(fid>=0);
                fprintf(fid,'XFOIL merged sweeps | UIUC %s | Re=%d\n alpha CL CD CDp CM\n ----- ----- ----- ----- -----\n',name,R);
                fprintf(fid,'%10.4f %12.6f %12.7f 0 0\n',d'); fclose(fid);
                movefile([dst '.new'],dst,'f');
            elseif isfile(dst)
                delete(dst); % never silently reuse a failed forced run
            end
        end
        if size(d,1)<8
            missing{end+1}=stem; gap=NaN; amin=NaN; amax=NaN; %#ok<AGROW>
        else
            gap=max(diff(d(:,1))); amin=min(d(:,1)); amax=max(d(:,1));
        end
        rows(end+1,:)={name,R,size(d,1),amin,amax,gap}; %#ok<AGROW>
        fprintf('%s: %d converged unique rows\n',stem,size(d,1));
    end
end
writetable(cell2table(rows,'VariableNames',{'Airfoil','Re','Rows','AlphaMin','AlphaMax','MaxAlphaGap'}),fullfile(dataRoot,'polar_preparation.csv'));
assert(isempty(missing),'Incomplete polar grid; inspect XFOIL logs and rerun. Missing: %s',strjoin(missing,', '));
fprintf('Prepared %d polar datasets in %s. Gaps remain possible; solver rejects invalid interpolation.\n',numel(names)*numel(re),folder);
end

function d=readV5Polar(path)
% Read XFOIL's standard alpha CL CD CDp CM ... table after dashed header.
fid=fopen(path,'r'); if fid<0, error('Cannot open %s',path); end
cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
d=zeros(0,3); started=false;
while ~feof(fid)
    s=fgetl(fid); if ~ischar(s), break; end
    if ~started, if ~isempty(regexp(s,'^\s*-{3,}\s+-{3,}','once')), started=true; end; continue; end
    v=sscanf(s,'%f');
    if numel(v)>=5 && all(isfinite(v(1:3))) && v(3)>0, d(end+1,:)=v(1:3)'; end %#ok<AGROW>
end
if ~isempty(d), [~,ix]=unique(d(:,1)); d=d(ix,:); end
end
