%% exp_gabor_real.m - Khao sat cau hinh Gabor tren 10 anh tuning that
% Nguoi phu trach: A6 (Gabor) + A8 (tich hop F1 minutiae, NFIQ2 & kiem dinh)
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(rootDir, 'experiments'));
addpath(genpath(fullfile(rootDir, 'src')));
addpath(fullfile(rootDir, 'config'));
clear functions; rehash;

cfg = config();

%% 1. CAU HINH KHAO SAT
sigmaN  = [0.10 0.20];             % muc nhieu AWGN (cfg.noise.awgn.levels)
mulList = [0.7 1.0 1.4];
nThList = [8 16 32];
estThetaShift = 0;                 % estOrient.m da tra dung chuan CONVENTIONS muc 2

logDir  = fullfile(rootDir, 'logs');                 if ~exist(logDir, 'dir'), mkdir(logDir); end
figDir  = fullfile(rootDir, 'docs', 'figures');      if ~exist(figDir, 'dir'), mkdir(figDir); end
tuneDir = fullfile(rootDir, 'results', 'gabor_tune'); if ~exist(tuneDir, 'dir'), mkdir(tuneDir); end

% Kiem tra NFIQ2 CLI tren may
nfiqParams = cfg.eval.nfiq2;
if isempty(nfiqParams.exe) && isfile('C:\Program Files\NFIQ 2\bin\nfiq2.exe')
    nfiqParams.exe = 'C:\Program Files\NFIQ 2\bin\nfiq2.exe';
end
hasNFIQ2 = (~isempty(nfiqParams.exe) && isfile(nfiqParams.exe));
if ~hasNFIQ2
    [stNfiq, ~] = system('nfiq2 --version');
    hasNFIQ2 = (stNfiq == 0);
end
fprintf('Trang thai NFIQ2 tren may: %s\n', ternaryStr(hasNFIQ2, 'SAN SANG', 'CHUA CAI (se hien NaN)'));

% Ham uoc luong ban do huong & tan so
if isTrueFunction('estOrient')
    estFun = @(In, mk) estimateMapsHelper(In, mk, cfg);
else
    estFun = [];
end

%% 2. NAP 10 ANH TUNING THAT TU data/lists/tuning.csv + data/raw/
files = readTuningList(cfg.data.lists.tuning);
nMax  = min(numel(files), cfg.stage.M2.maxImages);
cases = {};
for i = 1:nMax
    pImg = fullfile(cfg.paths.raw, files{i});
    if ~isfile(pImg)
        warning('Khong thay anh: %s', pImg);
        continue;
    end
    [Ic, mk] = loadAndPrepImage(pImg, cfg);
    if ~isempty(estFun)
        [thO, frO] = estFun(Ic, mk);
    else
        thO = estOrientSobel(Ic);
        frO = cfg.freq.default * ones(size(Ic));
    end
    cases{end+1} = struct('name', files{i}, 'I', Ic, 'mask', mk, ...
        'thO', thO, 'frO', frO, 'thE', [], 'frE', []); %#ok<SAGROW>
end

if isempty(cases)
    error('exp_gabor_real:NoData', 'Khong nap duoc anh nao tu %s', cfg.paths.raw);
end
fprintf('Da nap %d anh tuning that.\n', numel(cases));

nC = numel(cases);
nL = numel(sigmaN);
pMean = cfg.freq.default;

% Trich minutiae chuan (ground truth) 1 lan cho moi anh sach
minuRefs = cell(1, nC);
for c = 1:nC
    [minuRefs{c}, ~] = postprocess(cases{c}.I, cases{c}.mask, cfg.post);
end

%% 3. LUOI KHAO SAT GABOR
nCfg = numel(mulList) * numel(nThList) * 2 * 2;
% Cot: 1:mul 2:nTheta 3:interp 4:src 5:psnrM 6:psnrS 7:ssimM 8:F1M 9:F1S 10:nfiqM 11:nfiqS 12:time
rows = zeros(nCfg, 12);
detailMap = containers.Map();
r = 0;

for im = 1:numel(mulList)
  for it = 1:numel(nThList)
    p = defaultGaborParams();
    p.sigmaMul = mulList(im);
    p.nTheta   = nThList(it);
    p.bank     = gaborBank(p);
    for src = 1:2                          % 1 = oracle, 2 = uoc luong
      for itp = 0:1
        q = p;
        q.interp = (itp == 1);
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

        key = sprintf('m%.1f_t%d_i%d_s%d', mulList(im), nThList(it), itp, src);
        detailMap(key) = struct('psnr', ps, 'ssim', ss, 'F1', f1, 'nfiq2', nf);
      end
    end
  end
end

%% 4. GHI CSV & IN BANG TONG HOP
T = array2table(rows, 'VariableNames', {'sigmaMul','nTheta','interp','src_1or_2est', ...
    'psnr_mean','psnr_std','ssim_mean','F1_mean','F1_std','nfiq2_mean','nfiq2_std','time_s'});
writetable(T, fullfile(logDir, 'ablation_real.csv'));

fprintf('\n%-8s %-7s %-7s %-10s %-12s %-7s %-13s %-12s %-7s\n', ...
    'sigmaMul', 'nTheta', 'interp', 'huong', 'PSNR+-std', 'SSIM', 'F1+-std', 'NFIQ2+-std', 'time/s');
for k = 1:nCfg
    sn = ternaryStr(rows(k, 4) == 1, 'oracle', 'uoc luong');
    fprintf('%-8.1f %-7d %-7d %-10s %5.2f+-%-5.2f %-7.3f %.3f+-%.3f  %5.1f+-%-5.1f %-7.3f\n', ...
        rows(k,1), rows(k,2), rows(k,3), sn, rows(k,5), rows(k,6), rows(k,7), ...
        rows(k,8), rows(k,9), rows(k,10), rows(k,11), rows(k,12));
end

%% 5. DOI CHIEU TRUC TIEP sigmaMul = 0.7 vs 1.0 CHO A6 CHOT CAU HINH
compRows = {};
fprintf('\n================================================================================\n');
fprintf('DOI CHIEU sigmaMul (0.7 vs 1.0) TAI nTheta = 16, interp = 0 (10 anh tuning)\n');
fprintf('================================================================================\n');
for src = [2 1]
    sn = ternaryStr(src == 2, 'uoc luong', 'oracle');
    fprintf('\n--- Che do huong: %s ---\n', sn);
    for sm = [0.7 1.0]
        idx = (rows(:,1) == sm) & (rows(:,2) == 16) & (rows(:,3) == 0) & (rows(:,4) == src);
        rw = rows(idx, :);
        fprintf('  sigmaMul = %.1f | PSNR: %5.2f +- %.2f dB | SSIM: %.4f | F1: %.4f +- %.4f | NFIQ2: %5.2f +- %.2f\n', ...
            sm, rw(5), rw(6), rw(7), rw(8), rw(9), rw(10), rw(11));
        compRows(end+1, :) = {sn, sm, rw(5), rw(6), rw(7), rw(8), rw(9), rw(10), rw(11)}; %#ok<AGROW>
    end
    d07 = detailMap(sprintf('m0.7_t16_i0_s%d', src));
    d10 = detailMap(sprintf('m1.0_t16_i0_s%d', src));
    pF1 = signrankSimple(d07.F1, d10.F1);
    pPs = signrankSimple(d07.psnr, d10.psnr);
    fprintf('  -> Kiem dinh Wilcoxon (0.7 vs 1.0): p(F1) = %.4g | p(PSNR) = %.4g\n', pF1, pPs);
end

Tcomp = cell2table(compRows, 'VariableNames', ...
    {'huong', 'sigmaMul', 'psnr_mean', 'psnr_std', 'ssim_mean', 'F1_mean', 'F1_std', 'nfiq2_mean', 'nfiq2_std'});
writetable(Tcomp, fullfile(tuneDir, 'gabor_sigmaMul_comparison.csv'));
fprintf('\nDa luu bang so sanh tai:\n  1) %s\n  2) %s\n', ...
    fullfile(logDir, 'ablation_real.csv'), fullfile(tuneDir, 'gabor_sigmaMul_comparison.csv'));
fprintf('DONE exp_gabor_real\n');

%% ===================== HAM PHU NOI BO =====================
function [theta, freq] = estimateMapsHelper(In, mask, cfg)
    [theta, ~] = estOrient(In, mask, cfg.orient);
    theta = mod(double(theta), pi);
    if isTrueFunction('estFreq')
        freq = estFreq(In, mask, theta, cfg.freq);
    else
        freq = cfg.freq.default * ones(size(In));
    end
end

function [Ic, mk] = loadAndPrepImage(pImg, cfg)
    if isTrueFunction('prepImage') && isTrueFunction('roiMask')
        Ic = prepImage(pImg, 'Block', cfg.prep.Block, 'Method', cfg.prep.Method, ...
            'ThrRatio', cfg.prep.ThrRatio, 'TargetMean', cfg.prep.TargetMean, ...
            'TargetStd', cfg.prep.TargetStd);
        Ic = min(max(double(Ic), 0), 1);
        mk = logical(roiMask(Ic, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, ...
            'ThrRatio', cfg.mask.ThrRatio));
        return;
    end
    % Du phong an toan (tranh goi file script co clc/clear o dau file)
    I = imread(pImg);
    if size(I, 3) == 3, I = rgb2gray(I); end
    I = im2double(I);
    [h, w] = size(I);
    blk = cfg.mask.Block;
    sMap = blockproc(I, [blk blk], @(b) std(b.data(:), 1));
    thr = graythresh(mat2gray(sMap)) * (max(sMap(:)) - min(sMap(:))) + min(sMap(:));
    mb = imfill(imopen(imclose(sMap > thr, ones(3)), ones(3)), 'holes');
    cc = bwconncomp(mb, 8);
    if cc.NumObjects > 1
        [~, kMax] = max(cellfun(@numel, cc.PixelIdxList));
        mb = false(size(mb));
        mb(cc.PixelIdxList{kMax}) = true;
    end
    mk = logical(imresize(mb, [h w], 'nearest'));
    if ~any(mk(:)), mk = true(h, w); end
    mu = mean(I(mk));  sd = max(std(I(mk), 1), 1e-6);
    Ic = min(max((I - mu) / sd * cfg.prep.TargetStd + cfg.prep.TargetMean, 0), 1);
end

function files = readTuningList(listFile)
    txt = strrep(fileread(listFile), char(13), '');
    lines = strsplit(txt, char(10));
    files = {};
    start = 0;
    for k = 1:numel(lines)
        parts = strsplit(lines{k}, ',');
        first = lower(strtrim(parts{1}));
        if any(strcmp(first, {'filename', 'file', 'name'}))
            start = k; break;
        end
    end
    for k = start+1:numel(lines)
        parts = strsplit(lines{k}, ',');
        s = strtrim(strrep(parts{1}, '"', ''));
        if ~isempty(s), files{end+1} = s; end %#ok<AGROW>
    end
end

function tf = isTrueFunction(name)
    tf = false;
    if exist(name, 'file') ~= 2, return; end
    fid = fopen(which(name), 'r');
    if fid < 0, return; end
    cl = onCleanup(@() fclose(fid)); %#ok<NASGU>
    while true
        ln = fgetl(fid);
        if ~ischar(ln), return; end
        ln = strtrim(strrep(ln, char([239 187 191]), ''));
        if isempty(ln) || ln(1) == '%', continue; end
        tf = strncmp(ln, 'function', 8);
        return;
    end
end

function p = signrankSimple(x, y)
    d = x(:) - y(:);
    d = d(isfinite(d) & d ~= 0);
    n = numel(d);
    if n < 2, p = 1.0; return; end
    [sv, ord] = sort(abs(d));
    r = zeros(n, 1); i = 1;
    while i <= n
        j = i;
        while j < n && sv(j+1) == sv(i), j = j + 1; end
        r(ord(i:j)) = (i + j) / 2;
        i = j + 1;
    end
    W = sum(r(d > 0));
    mu = n * (n + 1) / 4;
    sig = sqrt(max(n * (n + 1) * (2 * n + 1) / 24, eps));
    p = erfc(max(abs(W - mu) - 0.5, 0) / sig / sqrt(2));
end
