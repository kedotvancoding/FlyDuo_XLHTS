%% exp_gabor_real.m - khao sat cau hinh Gabor tren anh tuning (that), chon cau hinh tot nhat
% Nguoi phu trach: A6 (Gabor)
% Du lieu: moi anh mot file .mat trong data/tuning/ co cac bien
%   I_clean (double [0,1]), mask (logical), tuy chon theta_or, freq_or (oracle),
%   theta_est, freq_est (uoc luong tu anh nhieu).  Ten bien khac -> sua ham loadCase.
% Khong co file nao -> chay che do DEMO bang anh xoay tong hop.
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(rootDir, 'experiments'));
addpath(fullfile(rootDir, 'src', 'filters'), '-begin');
clear functions; rehash;

%% CAU HINH
dataDir  = fullfile(rootDir, 'data', 'tuning');
sigmaN   = [0.10 0.20];            % muc nhieu AWGN (cfg.noise.awgn.levels = 0.05 0.10 0.20)
mulList  = [0.7 1.0 1.4];
nThList  = [8 16 32];
estFun   = [];                     % hoac @(In, mask) deu tra [theta, freq]
estThetaShift = 0;                 % neu estOrient cua A4 con cong pi/2: dat = -pi/2 (hoac nho A4 sua)
logDir = fullfile(rootDir, 'logs');         if ~exist(logDir, 'dir'), mkdir(logDir); end
figDir = fullfile(rootDir, 'docs', 'figures'); if ~exist(figDir, 'dir'), mkdir(figDir); end

%% NAP DU LIEU
files = dir(fullfile(dataDir, '*.mat'));
cases = {};
if isempty(files)
    fprintf('DEMO: khong co file trong %s -> dung anh xoay tong hop (KHONG phai anh that)\n', dataDir);
    [Ic, mk, thO, frO] = makeSwirl(256);
    cases{1} = struct('name', 'demo_swirl', 'I', Ic, 'mask', mk, 'thO', thO, 'frO', frO, 'thE', [], 'frE', []);
else
    for i = 1:numel(files)
        cases{i} = loadTuningCase(fullfile(dataDir, files(i).name), files(i).name); %#ok<SAGROW>
    end
    fprintf('Nap %d anh tuning tu %s\n', numel(cases), dataDir);
end
nC = numel(cases);  nL = numel(sigmaN);
pMean = mean(defaultGaborParams().freqRange);

%% LUOI KHAO SAT
nCfg = numel(mulList) * numel(nThList) * 2 * 2;
rows = zeros(nCfg, 8);          % mul nTheta interp src psnr psnrStd ssim time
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
        ps = nan(nC * nL, 1);  ss = ps;  tt = ps;  n = 0;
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
          end
        end
        rows(r, :) = [mulList(im), nThList(it), itp, src, mean(ps, 'omitnan'), std(ps, 'omitnan'), mean(ss, 'omitnan'), mean(tt, 'omitnan')];
      end
    end
  end
end

%% GHI CSV VA IN BANG
T = array2table(rows, 'VariableNames', {'sigmaMul','nTheta','interp','src_1or_2est','psnr_mean','psnr_std','ssim_mean','time_s'});
writetable(T, fullfile(logDir, 'ablation_real.csv'));
fprintf('\n%-8s %-7s %-7s %-10s %-12s %-8s %-8s\n', 'sigmaMul', 'nTheta', 'interp', 'huong', 'PSNR+-std', 'SSIM', 'time/s');
for k = 1:nCfg
    if rows(k, 4) == 1, sn = 'oracle'; else, sn = 'uoc luong'; end
    fprintf('%-8.1f %-7d %-7d %-10s %5.2f+-%-5.2f %-8.3f %-8.3f\n', rows(k,1), rows(k,2), rows(k,3), sn, rows(k,5), rows(k,6), rows(k,7), rows(k,8));
end

%% CAU HINH TOT NHAT (theo huong uoc luong neu co, khong thi oracle)
srcPick = 2;  if all(isnan(rows(rows(:,4) == 2, 5))), srcPick = 1; end
sel = rows(rows(:,4) == srcPick, :);
best = max(sel(:, 5));
cand = sel(sel(:, 5) >= best - 0.1, :);                  % chenh < 0.1 dB -> chon cau hinh re hon
[~, ord] = sortrows([cand(:,2), cand(:,3), abs(cand(:,1) - 1)]);
b = cand(ord(1), :);
fprintf('\nCAU HINH TOT NHAT (huong %s): sigmaMul = %.1f, nTheta = %d, interp = %d, PSNR = %.2f dB (max %.2f)\n', ...
    ternaryStr(srcPick == 1, 'oracle', 'uoc luong'), b(1), b(2), b(3), b(5), best);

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
