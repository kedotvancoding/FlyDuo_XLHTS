%% exp_gabor_real.m - khao sat cau hinh Gabor tren anh tuning (that), chon cau hinh tot nhat
% Nguoi phu trach: A6 (Gabor) + A8 (bo sung chi so F1 minutiae & NFIQ2)
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(rootDir, 'experiments'));
addpath(genpath(fullfile(rootDir, 'src')));
addpath(fullfile(rootDir, 'config'));
clear functions; rehash;

cfg = config('M2');

%% CAU HINH
dataDir  = fullfile(rootDir, 'data', 'tuning');
sigmaN   = [0.10 0.20];            % muc nhieu AWGN (cfg.noise.awgn.levels = 0.05 0.10 0.20)
mulList  = [0.7 1.0 1.4];
nThList  = [8 16 32];
estThetaShift = 0;                 % neu estOrient cua A4 con cong pi/2: dat = -pi/2
logDir = fullfile(rootDir, 'logs');            if ~exist(logDir, 'dir'), mkdir(logDir); end
figDir = fullfile(rootDir, 'docs', 'figures'); if ~exist(figDir, 'dir'), mkdir(figDir); end

% Tu dong gan ham uoc luong huong/tan so cua A4 neu co trong src/orient/
if exist('estOrient', 'file') == 2 && exist('estFreq', 'file') == 2
    estFun = @(In, mk) estimateMapsHelper(In, mk, cfg);
else
    estFun = [];
end

% Kiem tra may co cai NFIQ2 hay khong de tranh chay cham khi chua cai
nfiqParams = cfg.eval.nfiq2;
if isempty(nfiqParams.exe) && isfile('C:\Program Files\NFIQ 2\bin\nfiq2.exe')
    nfiqParams.exe = 'C:\Program Files\NFIQ 2\bin\nfiq2.exe';
end
hasNFIQ2 = (~isempty(nfiqParams.exe) && isfile(nfiqParams.exe));
if ~hasNFIQ2
    [stNfiq, ~] = system('nfiq2 --version');
    hasNFIQ2 = (stNfiq == 0);
end

%% NAP DU LIEU (uu tien data/tuning/*.mat -> data/lists/tuning.csv -> DEMO)
files = dir(fullfile(dataDir, '*.mat'));
cases = {};
if ~isempty(files)
    for i = 1:numel(files)
        cases{i} = loadTuningCase(fullfile(dataDir, files(i).name), files(i).name); %#ok<SAGROW>
    end
    fprintf('Nap %d anh tuning (.mat) tu %s\n', numel(cases), dataDir);
elseif isfile(cfg.data.lists.tuning)
    Tlist = readtable(cfg.data.lists.tuning, 'TextType', 'char');
    colName = Tlist.Properties.VariableNames{1};
    for c = 1:numel(Tlist.Properties.VariableNames)
        vn = lower(Tlist.Properties.VariableNames{c});
        if contains(vn, 'file') || contains(vn, 'name')
            colName = Tlist.Properties.VariableNames{c};
            break;
        end
    end
    nMax = min(height(Tlist), cfg.data.nTuning);
    for i = 1:nMax
        fn = strtrim(Tlist.(colName){i});
        pImg = findImageRecursive(cfg.paths.raw, fn);
        if isempty(pImg), continue; end
        Ic = callPrepSafe(pImg, cfg.prep);
        mk = callMaskSafe(Ic, cfg.mask);
        cases{end+1} = struct('name', fn, 'I', Ic, 'mask', mk, ...
            'thO', [], 'frO', [], 'thE', [], 'frE', []); %#ok<SAGROW>
    end
    fprintf('Nap %d anh tuning that tu %s\n', numel(cases), cfg.data.lists.tuning);
end

if isempty(cases)
    fprintf('DEMO: chua co du lieu that -> dung anh xoay tong hop (KHONG phai anh that)\n');
    [Ic, mk, thO, frO] = makeSwirl(256);
    cases{1} = struct('name', 'demo_swirl', 'I', Ic, 'mask', mk, 'thO', thO, 'frO', frO, 'thE', [], 'frE', []);
end

nC = numel(cases);  nL = numel(sigmaN);
pMean = mean(defaultGaborParams().freqRange);

% Trich minutiae chuan (ground truth) 1 lan duy nhat cho tung anh sach
minuRefs = cell(1, nC);
for c = 1:nC
    [minuRefs{c}, ~] = postprocess(cases{c}.I, cases{c}.mask, cfg.post);
end

%% LUOI KHAO SAT
nCfg = numel(mulList) * numel(nThList) * 2 * 2;
% Cot: 1:mul 2:nTheta 3:interp 4:src 5:psnrM 6:psnrS 7:ssimM 8:F1M 9:F1S 10:nfiqM 11:nfiqS 12:time
rows = zeros(nCfg, 12);
hasOr = all(cellfun(@(c) ~isempty(c.thO) && ~isempty(c.frO), cases));
r = 0;
for im = 1:numel(mulList)
  for it = 1:numel(nThList)
    p = defaultGaborParams();
    p.sigmaMul = mulList(im);  p.nTheta = nThList(it);  p.bank = gaborBank(p);
    for src = 1:2                          % 1 = oracle, 2 = uoc luong
      for itp = 0:1
        q = p;  q.interp = (itp == 1);
        r = r + 1;
        ps = nan(nC * nL, 1);  ss = ps;  f1 = ps;  nf = ps;  tt = ps;
        n = 0;
        for c = 1:nC
          cs = cases{c};
          for l = 1:nL
            n = n + 1;
            In = addNoiseAWGN(cs.I, sigmaN(l), 1000 + c);
            [th, fr, ok] = gaborGetMaps(cs, In, src, estFun, estThetaShift, pMean);
            if ~ok, continue; end
            t0 = tic;
            E = filterGabor(In, cs.mask, th, fr, q);
            tt(n) = toc(t0);

            ps(n) = psnrMask(E, cs.I, cs.mask);
            ss(n) = ssimMask(E, cs.I, cs.mask);

            % Chi so F1 minutiae va NFIQ2 (A8)
            [minuEnh, ~] = postprocess(E, cs.mask, cfg.post);
            [~, ~, f1(n)] = matchMinutiae(minuEnh, minuRefs{c}, cfg.eval.match);
            if hasNFIQ2
                nf(n) = runNFIQ2(E, nfiqParams);
            end
          end
        end
        rows(r, :) = [mulList(im), nThList(it), itp, src, ...
            mean(ps, 'omitnan'), std(ps, 'omitnan'), mean(ss, 'omitnan'), ...
            mean(f1, 'omitnan'), std(f1, 'omitnan'), ...
            mean(nf, 'omitnan'), std(nf, 'omitnan'), mean(tt, 'omitnan')];
      end
    end
  end
end

%% GHI CSV VA IN BANG
T = array2table(rows, 'VariableNames', {'sigmaMul','nTheta','interp','src_1or_2est', ...
    'psnr_mean','psnr_std','ssim_mean','F1_mean','F1_std','nfiq2_mean','nfiq2_std','time_s'});
writetable(T, fullfile(logDir, 'ablation_real.csv'));

fprintf('\n%-8s %-7s %-7s %-10s %-12s %-7s %-13s %-12s %-7s\n', ...
    'sigmaMul', 'nTheta', 'interp', 'huong', 'PSNR+-std', 'SSIM', 'F1+-std', 'NFIQ2+-std', 'time/s');
for k = 1:nCfg
    if rows(k, 4) == 1, sn = 'oracle'; else, sn = 'uoc luong'; end
    fprintf('%-8.1f %-7d %-7d %-10s %5.2f+-%-5.2f %-7.3f %.3f+-%.3f  %5.1f+-%-5.1f %-7.3f\n', ...
        rows(k,1), rows(k,2), rows(k,3), sn, rows(k,5), rows(k,6), rows(k,7), ...
        rows(k,8), rows(k,9), rows(k,10), rows(k,11), rows(k,12));
end

%% BANG TOM TAT RIENG CHO A6 CHOT sigmaMul (0.7 vs 1.0, nTheta = 16, interp = 0)
srcPick = 2;  if all(isnan(rows(rows(:,4) == 2, 5))), srcPick = 1; end
fprintf('\n=== DOI CHIEU sigmaMul (0.7 vs 1.0) TAI nTheta=16, interp=0 (%s) ===\n', ...
    ternaryStr(srcPick == 1, 'oracle', 'uoc luong'));
for sm = [0.7 1.0]
    idx = (rows(:,1) == sm) & (rows(:,2) == 16) & (rows(:,3) == 0) & (rows(:,4) == srcPick);
    if any(idx)
        rw = rows(idx, :);
        fprintf('  sigmaMul = %.1f -> PSNR: %.2f+-%.2f dB | SSIM: %.3f | F1: %.4f+-%.4f | NFIQ2: %.2f+-%.2f\n', ...
            sm, rw(5), rw(6), rw(7), rw(8), rw(9), rw(10), rw(11));
    end
end

%% CAU HINH TOT NHAT (theo huong uoc luong neu co, khong thi oracle)
sel = rows(rows(:,4) == srcPick, :);
best = max(sel(:, 5));
cand = sel(sel(:, 5) >= best - 0.1, :);                  % chenh < 0.1 dB -> chon cau hinh re hon
[~, ord] = sortrows([cand(:,2), cand(:,3), abs(cand(:,1) - 1)]);
b = cand(ord(1), :);
fprintf('\nCAU HINH TOT NHAT (huong %s): sigmaMul = %.1f, nTheta = %d, interp = %d, PSNR = %.2f dB, F1 = %.4f\n', ...
    ternaryStr(srcPick == 1, 'oracle', 'uoc luong'), b(1), b(2), b(3), b(5), b(8));

%% gainComp bat/tat tai cau hinh tot nhat
for gc = [true false]
    p = defaultGaborParams();  p.sigmaMul = b(1);  p.nTheta = b(2);  p.interp = (b(3) == 1);  p.gainComp = gc;
    p.bank = gaborBank(p);
    v = nan(nC * nL, 1);  n = 0;
    for c = 1:nC
        for l = 1:nL
            n = n + 1;  cs = cases{c};
            In = addNoiseAWGN(cs.I, sigmaN(l), 1000 + c);
            [th, fr, ok] = gaborGetMaps(cs, In, srcPick, estFun, estThetaShift, pMean);
            if ok, v(n) = psnrMask(filterGabor(In, cs.mask, th, fr, p), cs.I, cs.mask); end
        end
    end
    fprintf('gainComp = %d : %.2f dB\n', gc, mean(v, 'omitnan'));
end

%% oracle vs uoc luong, loi huong
if hasOr
    e = nan(nC * nL, 1);  n = 0;
    for c = 1:nC
        for l = 1:nL
            n = n + 1;  cs = cases{c};
            In = addNoiseAWGN(cs.I, sigmaN(l), 1000 + c);
            [thE, ~, ok] = gaborGetMaps(cs, In, 2, estFun, estThetaShift, pMean);
            if ok, e(n) = angErrDeg(thE, cs.thO, cs.mask); end
        end
    end
    fprintf('Loi huong uoc luong so voi oracle: %.2f do (trung binh)\n', mean(e, 'omitnan'));
    a1 = rows(rows(:,1) == b(1) & rows(:,2) == b(2) & rows(:,3) == b(3) & rows(:,4) == 1, 5);
    a2 = rows(rows(:,1) == b(1) & rows(:,2) == b(2) & rows(:,3) == b(3) & rows(:,4) == 2, 5);
    fprintf('Cung cau hinh: oracle %.2f dB | uoc luong %.2f dB\n', a1, a2);
end

%% HINH VI DU (anh dau tien, muc nhieu lon nhat)
cs = cases{1};  In = addNoiseAWGN(cs.I, sigmaN(end), 1000 + 1);
p = defaultGaborParams();  p.sigmaMul = b(1);  p.nTheta = b(2);  p.interp = (b(3) == 1);
[th, fr, ok] = gaborGetMaps(cs, In, srcPick, estFun, estThetaShift, pMean);
if ok
    E = filterGabor(In, cs.mask, th, fr, p);
    fig = figure('Visible', 'off', 'Position', [50 50 1200 330]);
    subplot(1,3,1); imshow(cs.I); title('Sach');
    subplot(1,3,2); imshow(In);   title(sprintf('Nhieu %.2f (%.1f dB)', sigmaN(end), psnrMask(In, cs.I, cs.mask)));
    subplot(1,3,3); imshow(E);    title(sprintf('Gabor (%.1f dB)', psnrMask(E, cs.I, cs.mask)));
    exportgraphics(fig, fullfile(figDir, 'real_vi_du.png'), 'Resolution', 200);
    close(fig);
    fprintf('Da luu docs/figures/real_vi_du.png\n');
end
fprintf('DONE exp_gabor_real\n');

%% ===================== Ham phu tro noi bo =====================
function [theta, freq] = estimateMapsHelper(In, mask, cfg)
    op = cfg.orient;
    if nargin('estOrient') == 4
        theta = estOrient(In, mask, op.blockSize, op.smoothFactor);
    else
        theta = estOrient(In, mask, op);
    end
    if isfield(op, 'outputIsRidgeDir') && op.outputIsRidgeDir
        theta = theta - pi/2;
    end
    theta = mod(theta, pi);
    freq = estFreq(In, mask, theta, cfg.freq);
end

function I = callPrepSafe(pImg, prepCfg)
    if exist('prepImage', 'file') == 2
        if nargin('prepImage') >= 2
            I = prepImage(pImg, prepCfg);
        else
            I = prepImage(pImg);
        end
    else
        I = imread(pImg);
        if size(I, 3) == 3, I = rgb2gray(I); end
        I = im2double(I);
    end
end

function mk = callMaskSafe(Ic, maskCfg)
    if exist('roiMask', 'file') == 2
        if nargin('roiMask') >= 2
            mk = roiMask(Ic, maskCfg);
        else
            mk = roiMask(Ic);
        end
        mk = logical(mk);
    else
        mk = true(size(Ic));
    end
end

function p = findImageRecursive(rawDir, name)
    p = '';
    if ~exist(rawDir, 'dir'), return; end
    dirs = strsplit(genpath(rawDir), pathsep);
    for k = 1:numel(dirs)
        if isempty(dirs{k}), continue; end
        q = fullfile(dirs{k}, name);
        if isfile(q), p = q; return; end
    end
end
