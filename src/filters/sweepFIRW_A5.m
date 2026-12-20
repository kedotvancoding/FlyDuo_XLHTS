function summary = sweepFIRW_A5(phase, maxImages)
% SWEEPFIRW_A5 Controlled A5 ablation: five windows x N=[9 15 21 31].
% Usage: summary = sweepFIRW_A5('tuning')  (A5, BEFORE freeze)
%        summary = sweepFIRW_A5('test')    (22/12, ONLY AFTER freeze)
% Optional maxImages is for debugging; do NOT report partial runs as final.
% Owner: A5 (Ho Dat). No edits to A1's config.m or run_all.m.
% Evaluates exact pipeline: prepImage, ROI, seeded noise, estOrient/estFreq,
% FIRW -> matchStats -> evalQuality and postprocess/matchMinutiae.
% Outputs: results/A5_tuning or results/A5_test: trials.csv, sweep_summary.csv,
%           best_tuning_config.txt (tuning only), ablation_F1.png,
%           comparison_summary.csv (noisy and all four baselines).
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'config')); addpath(genpath(fullfile(root,'src')));
if nargin<1 || isempty(phase), phase='tuning'; end
phase=lower(char(phase));
assert(any(strcmp(phase,{'tuning','test'})),'Choose tuning or test');
cfg=config();
if strcmp(phase,'test') && ~cfg.frozen
    error('A5:Freeze','Test ablation forbidden while cfg.frozen=false; ask A1 to freeze first.');
end
srcCsv=cfg.data.lists.(phase);
assert(exist(srcCsv,'file')==2,'Cannot find image list %s',srcCsv);
files=a5ReadFileList(srcCsv);
if nargin>=2 && ~isempty(maxImages)
    assert(maxImages>=1 && mod(maxImages,1)==0,'maxImages must be integer');
    files=files(1:min(numel(files),maxImages));
end
assert(~isempty(files),'Empty image list');
assert(exist('matchStats','file')==2 && exist('postprocess','file')==2, ...
    'Missing utils/eval functions; use latest team repository.');
outDir=fullfile(cfg.paths.results,['A5_' phase]);
if ~exist(outDir,'dir'), mkdir(outDir); end
windows={'rect','bartlett','hann','hamming','blackman'};
Ns=[9 15 21 31];
% Keep all other FIRW parameters fixed throughout sweep.
p=cfg.filters.firw;
if ~isfield(p,'blend') || isempty(p.blend), p.blend=1; end
if ~isfield(p,'roiErode') || isempty(p.roiErode), p.roiErode=0; end
if ~isfield(p,'dcGain') || isempty(p.dcGain), p.dcGain=0.5; end
assert(p.nTheta==16,'A5 tuning requires exactly 16 orientation bins');
noiseTypes=cfg.noise.typesGrid;
trial=struct('file',{},'noise',{},'levelIdx',{},'filter',{},'window',{},'N',{}, ...
    'PSNR',{},'SSIM',{},'P',{},'R',{},'F1',{},'F1type',{},'time_s',{});
idx=0;
for i=1:numel(files)
    fname=char(files(i)); src=fullfile(cfg.paths.raw,fname);
    assert(exist(src,'file')==2,'Missing data/raw file: %s',src);
    raw=imread(src); if size(raw,3)==3, raw=rgb2gray(raw); end
    prepArgs=a5Names(cfg.prep); I=prepImage(raw,prepArgs{:});
    I=min(max(double(I),0),1);
    maskArgs=a5Names(cfg.mask); mask=logical(roiMask(I,maskArgs{:}));
    assert(isequal(size(mask),size(I)) && any(mask(:)),'Invalid/empty ROI: %s',fname);
    ref=postprocess(I,mask,cfg.post);
    for t=1:numel(noiseTypes)
        typ=noiseTypes{t}; ti=find(strcmp(cfg.noise.typesAll,typ));
        for lv=1:cfg.noise.nLevels
            settings=struct();
            if strcmp(typ,'blur') && isfield(cfg.noise.blur,'contrast')
                settings.contrast=cfg.noise.blur.contrast(lv);
            end
            extra={'fIn','fOut','angle','fc'};
            for h=1:numel(extra)
                if isfield(cfg.noise.(typ),extra{h})
                    settings.(extra{h})=cfg.noise.(typ).(extra{h});
                end
            end
            In=addNoise(I,typ,cfg.noise.(typ).levels(lv),cfg.seedFor(i,ti,lv),settings);
            if cfg.run.oracle
                [th,~]=estOrient(I,mask,cfg.orient);
                fr=estFreq(I,mask,th,cfg.freq);
            else
                [th,~]=estOrient(In,mask,cfg.orient);
                try
                    fr=estFreq(In,mask,th,cfg.freq);
                catch err
                    warning('A5:FreqFallback','estFreq failed: %s',err.message);
                    fr=cfg.freq.default*ones(size(I));
                end
            end
            th=mod(double(th),pi); th(~isfinite(th))=0;
            fr=double(fr); fr(~isfinite(fr))=cfg.freq.default;
            fr=min(max(fr,cfg.freq.range(1)),cfg.freq.range(2));
            % Reference and baseline comparisons under the very same noise.
            baseNames=[{'noisy'},cfg.baselines];
            for b=1:numel(baseNames)
                name=baseNames{b}; tic;
                if strcmp(name,'noisy'), J=In;
                else
                    switch name
                        case {'mean5','mean3'}, J=filterMean(In,mask,th,fr,cfg.filters.(name));
                        case 'gauss', J=filterGauss(In,mask,th,fr,cfg.filters.gauss);
                        case 'median', J=filterMedian(In,mask,th,fr,cfg.filters.median);
                        case 'wiener', J=filterWiener(In,mask,th,fr,cfg.filters.wiener);
                        otherwise, error('A5:Baseline','Unexpected baseline: %s',name);
                    end
                end
                elapsed=toc;
                [ps,ss,pr,re,f1,ft]=a5Score(J,I,mask,ref,cfg);
                idx=idx+1;
                trial(idx)=a5Record(fname,typ,lv,name,'',NaN,ps,ss,pr,re,f1,ft,elapsed); %#ok<AGROW>
            end
            for w=1:numel(windows)
                p.window=windows{w};
                for k=1:numel(Ns)
                    p.N=Ns(k);
                    tic;
                    J=filterFIRW(In,mask,th,fr,p);
                    % This step is mandatory to compare with run_all.m.
                    J=matchStats(J,mask,cfg.prep.TargetMean,cfg.prep.TargetStd);
                    elapsed=toc;
                    [ps,ss,pr,re,f1,ft]=a5Score(J,I,mask,ref,cfg);
                    idx=idx+1;
                    trial(idx)=a5Record(fname,typ,lv,'firw',p.window,p.N,ps,ss,pr,re,f1,ft,elapsed); %#ok<AGROW>
                end
            end
        end
    end
    fprintf('A5 %s: %d/%d %s\n',phase,i,numel(files),fname);
end
T=struct2table(trial);
writetable(T,fullfile(outDir,'trials.csv'));
isFir=strcmp(T.filter,'firw');
rows=struct('window',{},'N',{},'n',{},'F1',{},'F1_std',{},'recall',{}, ...
    'precision',{},'PSNR',{},'SSIM',{},'time_s',{});
for w=1:numel(windows)
    for k=1:numel(Ns)
        sel=isFir & strcmp(T.window,windows{w}) & T.N==Ns(k);
        rows(end+1)=struct('window',windows{w},'N',Ns(k),'n',sum(sel), ...
            'F1',mean(T.F1(sel),'omitnan'),'F1_std',std(T.F1(sel),'omitnan'), ...
            'recall',mean(T.R(sel),'omitnan'),'precision',mean(T.P(sel),'omitnan'), ...
            'PSNR',mean(T.PSNR(sel),'omitnan'),'SSIM',mean(T.SSIM(sel),'omitnan'), ...
            'time_s',mean(T.time_s(sel),'omitnan')); %#ok<AGROW>
    end
end
summary=struct2table(rows);
writetable(summary,fullfile(outDir,'sweep_summary.csv'));
comp=struct('filter',{},'n',{},'F1',{},'recall',{},'precision',{},'PSNR',{},'SSIM',{});
for b=1:numel(baseNames)
    sel=strcmp(T.filter,baseNames{b});
    comp(end+1)=struct('filter',baseNames{b},'n',sum(sel), ...
        'F1',mean(T.F1(sel),'omitnan'),'recall',mean(T.R(sel),'omitnan'), ...
        'precision',mean(T.P(sel),'omitnan'),'PSNR',mean(T.PSNR(sel),'omitnan'), ...
        'SSIM',mean(T.SSIM(sel),'omitnan')); %#ok<AGROW>
end
writetable(struct2table(comp),fullfile(outDir,'comparison_summary.csv'));
if strcmp(phase,'tuning')
    [bestValue,bestIdx]=max(summary.F1);
    assert(isfinite(bestValue),'No finite F1 values; inspect trial log.');
    [fid,msg]=fopen(fullfile(outDir,'best_tuning_config.txt'),'w');
    assert(fid>=0,msg);
    fprintf(fid,'TUNING ONLY; A1 must approve BEFORE freezing.\n');
    fprintf(fid,'cfg.filters.firw.window = ''%s'';\n',summary.window{bestIdx});
    fprintf(fid,'cfg.filters.firw.N = %d;\n',summary.N(bestIdx));
    fprintf(fid,'Observed mean F1 (tuning): %.6f\n',bestValue);
    fprintf(fid,'Other frozen params: bpRel=%g, lpCut=%g, dcGain=%g, blend=%g, roiErode=%g, nTheta=%d\n', ...
        p.bpRel,p.lpCut,p.dcGain,p.blend,p.roiErode,p.nTheta);
    fclose(fid);
end
try
    fig=figure('Visible','off');
    for w=1:numel(windows)
        sel=strcmp(summary.window,windows{w});
        plot(summary.N(sel),summary.F1(sel),'-o','DisplayName',windows{w}); hold on;
    end
    xlabel('N (taps)'); ylabel('Mean minutiae F1');
    title(['A5 FIR-W ablation - ' phase]); grid on; legend('Location','best');
    saveas(fig,fullfile(outDir,'ablation_F1.png')); close(fig);
catch err
    warning('A5:Plot','Cannot save plot: %s',err.message);
end
fprintf('PASS A5 %s: %d trials, 20 FIRW configurations; results in %s\n', ...
    phase,height(T),outDir);
end

function files=a5ReadFileList(listFile)
    txt=fileread(listFile);
    txt=strrep(txt,char(13),'');
    txt=strrep(txt,char([239 187 191]),'');
    lines=strsplit(txt,char(10));
    start=0;
    for k=1:numel(lines)
        parts=strsplit(lines{k},',');
        first=lower(strtrim(parts{1}));
        if any(strcmp(first,{'filename','file','name'}))
            start=k; break;
        end
    end
    assert(start>0,'Missing filename/file/name header in %s',listFile);
    out={};
    for k=start+1:numel(lines)
        parts=strsplit(lines{k},',');
        s=strtrim(strrep(parts{1},'"',''));
        if ~isempty(s), out{end+1}=s; end %#ok<AGROW>
    end
    files=string(out);
end
function args=a5Names(s)
    keys=fieldnames(s); args=cell(1,2*numel(keys));
    for z=1:numel(keys)
        args{2*z-1}=keys{z}; args{2*z}=s.(keys{z});
    end
end
function [ps,ss,pr,re,f1,ft]=a5Score(J,I,mask,ref,cfg)
    q=evalQuality(J,I,mask); ps=q.psnr; ss=q.ssim;
    minu=postprocess(J,mask,cfg.post);
    [pr,re,f1]=matchMinutiae(minu,ref,cfg.eval.match);
    p2=cfg.eval.match; p2.useType=true;
    [~,~,ft]=matchMinutiae(minu,ref,p2);
end
function r=a5Record(file,noise,lv,filter,window,N,ps,ss,P,R,F1,F1type,time)
    r=struct('file',file,'noise',noise,'levelIdx',lv,'filter',filter, ...
        'window',window,'N',N,'PSNR',ps,'SSIM',ss,'P',P,'R',R, ...
        'F1',F1,'F1type',F1type,'time_s',time);
end
