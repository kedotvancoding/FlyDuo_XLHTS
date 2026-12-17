%% run_eval_M3.m - Chay tron bo nhiem vu danh gia M3 cua A8 va xuat vao results/M3/
% Bao gom:
%   1) Kiem tra anh sach qua pipeline (checkCleanPipeline -> clean_*.csv)
%   2) Cham diem NFIQ2 goc va truoc/sau loc tren anh that FVC2004 (DB1, DB2, DB3, DB4)
%   3) Thong ke mean +- std, kiem dinh cap Wilcoxon & ve toan bo bieu do M3
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(rootDir, 'src')));
addpath(fullfile(rootDir, 'config'));
addpath(fullfile(rootDir, 'experiments'));
rehash;

cfg = config();
cfg.filters.gabor.bank     = gaborBank(cfg.filters.gabor);

% Bat NFIQ2 neu may da cai
if isempty(cfg.eval.nfiq2.exe) && isfile('C:\Program Files\NFIQ 2\bin\nfiq2.exe')
    cfg.eval.nfiq2.exe = 'C:\Program Files\NFIQ 2\bin\nfiq2.exe';
end
cfg.eval.useNFIQ2 = isfile(cfg.eval.nfiq2.exe) || (system('nfiq2 --version') == 0);

outM3 = fullfile(rootDir, 'results', 'M3');
if ~exist(outM3, 'dir'), mkdir(outM3); end

%% 1. KIEM TRA ANH SACH QUA PIPELINE (10 ANH TUNING)
fprintf('\n================ [1/3] KIEM TRA ANH SACH QUA PIPELINE ================\n');
repClean = checkCleanPipeline([], cfg, struct('outDir', outM3));
disp(repClean.summary);

%% 2. CHAM NFIQ2 GOC & TRUOC/SAU LOC TREN ANH THAT FVC2004
fprintf('\n================ [2/3] NFIQ2 TREN ANH THAT FVC2004 ================\n');
tuningFiles = readListSafe(cfg.data.lists.tuning, cfg.paths.raw);
testFiles   = readListSafe(cfg.data.lists.test,   cfg.paths.raw);

T_nfiq_tune = runNFIQ2Batch(tuningFiles, cfg.eval.nfiq2, fullfile(outM3, 'nfiq2_fvc2004_tuning.csv'));
T_nfiq_test = runNFIQ2Batch(testFiles,   cfg.eval.nfiq2, fullfile(outM3, 'nfiq2_fvc2004_test.csv'));

% Danh gia NFIQ2 truoc/sau loc tren 15 anh that FVC2004 (5 DB1 + 5 DB2 + 5 DB3)
realSample = testFiles(1:min(15, numel(testFiles)));
filtNames  = [cfg.baselines, {'firw', 'gabor', 'stft'}];
baRows = {};
for i = 1:numel(realSample)
    fn = realSample{i};
    pImg = fullfile(cfg.paths.raw, fn);
    [Ic, mk] = prepSafe(pImg, cfg);
    [th, ~] = estOrient(Ic, mk, cfg.orient);
    th = mod(double(th), pi);
    fr = estFreq(Ic, mk, th, cfg.freq);
    fr = min(max(double(fr), cfg.freq.range(1)), cfg.freq.range(2));

    sRaw = runNFIQ2(Ic, cfg.eval.nfiq2);
    baRows(end+1, :) = {fn, 'raw_FVC2004', sRaw, 0}; %#ok<AGROW>
    for f = 1:numel(filtNames)
        fname = filtNames{f};
        fh = getFilterHandle(fname);
        Ie = double(fh(Ic, mk, th, fr, cfg.filters.(fname)));
        if any(strcmp(fname, {'firw', 'gabor', 'stft'}))
            Ie = matchStats(Ie, mk, cfg.prep.TargetMean, cfg.prep.TargetStd);
        end
        Ie = min(max(Ie, 0), 1);
        sEnh = runNFIQ2(Ie, cfg.eval.nfiq2);
        baRows(end+1, :) = {fn, fname, sEnh, sEnh - sRaw}; %#ok<AGROW>
    end
end
T_ba = cell2table(baRows, 'VariableNames', {'image', 'filter', 'nfiq2', 'nfiq2_gain'});
writetable(T_ba, fullfile(outM3, 'nfiq2_fvc2004_before_after.csv'));

%% 3. TONG HOP THONG KE, KIEM DINH WILCOXON & VE BIEU DO M3
fprintf('\n================ [3/3] THONG KE, WILCOXON & BIEU DO M3 ================\n');
rawFinal = fullfile(rootDir, 'results', 'FINAL', 'raw_results.csv');
rawM2    = fullfile(rootDir, 'results', 'M2',    'raw_results.csv');

if isfile(rawFinal)
    rawSource = rawFinal;
elseif isfile(rawM2)
    rawSource = rawM2;
else
    % Chay danh gia tren 5 anh tuning x 6 loai nhieu x 3 muc nhieu x 7 bo loc
    fprintf('Chua co results/M2/raw_results.csv -> chay luoi danh gia M3 (6 nhieu x 3 muc)...\n');
    nEvalImg = min(5, numel(tuningFiles));
    noises   = cfg.noise.typesGrid;
    rec = struct('image', {}, 'noise', {}, 'levelIdx', {}, 'level', {}, 'filter', {}, ...
                 'psnr', {}, 'ssim', {}, 'P', {}, 'R', {}, 'F1', {}, 'F1type', {}, ...
                 'nfiq2', {}, 'time', {});
    idx = 0;
    for i = 1:nEvalImg
        fn = tuningFiles{i};
        [I, mask] = prepSafe(fullfile(cfg.paths.raw, fn), cfg);
        [minuRef, ~] = postprocess(I, mask, cfg.post);
        for t = 1:numel(noises)
            tp = noises{t};
            tIdx = find(strcmp(cfg.noise.typesAll, tp));
            lvs  = cfg.noise.(tp).levels;
            for lv = 1:cfg.noise.nLevels
                sd = cfg.seedFor(i, tIdx, lv);
                opts = struct();
                if strcmp(tp, 'blur'), opts.contrast = cfg.noise.blur.contrast(lv); end
                if strcmp(tp, 'periodic')
                    opts.fIn = cfg.noise.periodic.fIn;
                    opts.fOut = cfg.noise.periodic.fOut;
                    opts.angle = cfg.noise.periodic.angle;
                end
                In = min(max(double(addNoise(I, tp, lvs(lv), sd, opts)), 0), 1);
                [th, ~] = estOrient(In, mask, cfg.orient);
                th = mod(double(th), pi);
                fr = min(max(double(estFreq(In, mask, th, cfg.freq)), cfg.freq.range(1)), cfg.freq.range(2));

                for f = 0:numel(filtNames)
                    if f == 0
                        fname = 'noisy'; Ie = In; dt = 0;
                    else
                        fname = filtNames{f};
                        fh = getFilterHandle(fname);
                        t0 = tic;
                        Ie = double(fh(In, mask, th, fr, cfg.filters.(fname)));
                        if any(strcmp(fname, {'firw', 'gabor', 'stft'}))
                            Ie = matchStats(Ie, mask, cfg.prep.TargetMean, cfg.prep.TargetStd);
                        end
                        Ie = min(max(Ie, 0), 1);
                        dt = toc(t0);
                    end
                    q = evalQuality(Ie, I, mask);
                    [minu, ~] = postprocess(Ie, mask, cfg.post);
                    [P, R, F1] = matchMinutiae(minu, minuRef, cfg.eval.match);
                    m2 = cfg.eval.match; m2.useType = true;
                    [~, ~, F1t] = matchMinutiae(minu, minuRef, m2);
                    nf = NaN;
                    if cfg.eval.useNFIQ2 && lv == 2
                        nf = runNFIQ2(Ie, cfg.eval.nfiq2);
                    end
                    idx = idx + 1;
                    rec(idx) = struct('image', fn, 'noise', tp, 'levelIdx', lv, 'level', lvs(lv), ...
                        'filter', fname, 'psnr', q.psnr, 'ssim', q.ssim, 'P', P, 'R', R, ...
                        'F1', F1, 'F1type', F1t, 'nfiq2', nf, 'time', dt);
                end
            end
        end
    end
    rawSource = fullfile(outM3, 'raw_results_M3.csv');
    writetable(struct2table(rec), rawSource);
end

stats = evalStats(rawSource, struct('outDir', outM3));
plotOut = plotEvalResults(rawSource, struct('outDir', outM3, 'visible', 'off'));
close all;

fprintf('\n=== HOAN TAT TOAN BO M3 CUA A8 TAI: %s ===\n', outM3);

%% ===================== HAM PHU =====================
function validFiles = readListSafe(csvPath, rawDir)
    txt = strrep(fileread(csvPath), char(13), '');
    lines = strsplit(txt, char(10));
    start = 0;
    for k = 1:numel(lines)
        parts = strsplit(lines{k}, ',');
        if any(strcmpi(strtrim(parts{1}), {'filename', 'file', 'name'}))
            start = k; break;
        end
    end
    validFiles = {};
    for k = start+1:numel(lines)
        parts = strsplit(lines{k}, ',');
        fn = strtrim(strrep(parts{1}, '"', ''));
        if ~isempty(fn) && isfile(fullfile(rawDir, fn))
            validFiles{end+1} = fn; %#ok<AGROW>
        end
    end
end

function [Ic, mk] = prepSafe(pImg, cfg)
    img = imread(pImg);
    if size(img, 3) == 3, img = rgb2gray(img); end
    Ic = prepImage(img, 'Block', cfg.prep.Block, 'Method', cfg.prep.Method, ...
                   'ThrRatio', cfg.prep.ThrRatio, 'TargetMean', cfg.prep.TargetMean, ...
                   'TargetStd', cfg.prep.TargetStd);
    mk = roiMask(Ic, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, ...
                 'ThrRatio', cfg.mask.ThrRatio);
end

function fh = getFilterHandle(name)
    switch name
        case 'mean5',  fh = @filterMean;
        case 'gauss',  fh = @filterGauss;
        case 'median', fh = @filterMedian;
        case 'wiener', fh = @filterWiener;
        case 'firw',   fh = @filterFIRW;
        case 'gabor',  fh = @filterGabor;
        case 'stft',   fh = @filterSTFT;
    end
end
