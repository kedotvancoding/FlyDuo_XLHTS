% TEST_EVAL Kiem thu toan bo cac ham danh gia cua A8 (tuan 1 -> tuan 3).
% Bao gom: evalQuality, postprocess, matchMinutiae, runNFIQ2,
%          runNFIQ2Batch, evalStats, checkCleanPipeline, plotEvalResults.
% Nguoi phu trach: A8 - Le Duc

rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(rootDir));

%% 1. Test evalQuality (PSNR, SSIM trong ROI)
I_ref = im2double(imread('cameraman.tif'));
mask  = true(size(I_ref));
mask(1:20, :) = false;

qSame = evalQuality(I_ref, I_ref, mask);
assert(isinf(qSame.psnr) && abs(qSame.ssim - 1) < 1e-6, ...
    'evalQuality: sai ket qua tren anh giong nhau');

rng(2026, 'twister');
I_noisy = min(max(I_ref + 0.05 * randn(size(I_ref)), 0), 1);
qNoisy = evalQuality(I_noisy, I_ref, mask);
assert(qNoisy.psnr > 20 && qNoisy.psnr < 35 && qNoisy.ssim > 0 && qNoisy.ssim < 1, ...
    'evalQuality: gia tri bat thuong tren anh nhieu');

%% 2. Test postprocess (lam manh, Crossing Number, loai bien & nhanh cut)
[X, Y] = meshgrid(1:160, 1:160);
I_syn = 0.5 + 0.45 * cos(2 * pi * (1/9) * X);
I_syn(75:85, 70:90) = 0.95; % tao khe dut van gia lap dau van
maskSyn = true(size(I_syn));
postParams = struct('margin', 16, 'spurLen', 10);

[minu, skel] = postprocess(I_syn, maskSyn, postParams);
assert(islogical(skel) && isequal(size(skel), size(I_syn)), ...
    'postprocess: skel sai kieu hoac kich thuoc');
assert(size(minu, 2) == 4 && size(minu, 1) >= 2, ...
    'postprocess: khong trich xuat duoc minutiae');
assert(all(minu(:, 3) >= 0 & minu(:, 3) < pi), ...
    'postprocess: goc theta nam ngoai [0, pi)');
assert(all(ismember(minu(:, 4), [1, 2])), ...
    'postprocess: cot type khac 1 hoac 2');

%% 3. Test matchMinutiae (ghep cap 1-1 va P/R/F1)
matchParams = struct('dist', 14, 'angle', pi/9, 'useType', false);
minuRef  = [50, 60, 0.2, 1; 100, 100, 1.5, 2];
minuTest = [55, 63, 0.25, 1; 100, 100, 2.5, 2; 150, 150, 0.1, 1];
[P, R, F1, nMatch] = matchMinutiae(minuTest, minuRef, matchParams);
assert(nMatch == 1 && abs(P - 1/3) < 1e-6 && abs(R - 1/2) < 1e-6 && abs(F1 - 0.4) < 1e-6, ...
    'matchMinutiae: tinh sai P, R hoac F1');

%% 4. Test runNFIQ2 (don anh)
nfiqParams = struct('exe', '');
sSingle = runNFIQ2(I_syn, nfiqParams);
assert(isnumeric(sSingle) && isscalar(sSingle), ...
    'runNFIQ2: phai tra ve 1 gia tri so (hoac NaN)');

%% 5. Test runNFIQ2Batch (cham hang loat tu CSV & xuat CSV)
tmpDir = tempname;
mkdir(tmpDir);
cleanupTmp = onCleanup(@() rmdir(tmpDir, 's')); %#ok<NASGU>

img1Path = fullfile(tmpDir, 'finger_1.png');
img2Path = fullfile(tmpDir, 'finger_2.png');
imwrite(I_syn, img1Path);
imwrite(I_syn, img2Path);

listCsv = fullfile(tmpDir, 'list.csv');
fid = fopen(listCsv, 'w');
fprintf(fid, 'file\nfinger_1.png\nfinger_2.png\n');
fclose(fid);

outNfiqCsv = fullfile(tmpDir, 'nfiq2_batch.csv');
batchParams = struct('exe', '', 'rawDir', tmpDir);
T_nfiq = runNFIQ2Batch(listCsv, batchParams, outNfiqCsv);
assert(istable(T_nfiq) && height(T_nfiq) == 2, ...
    'runNFIQ2Batch: bang dau ra sai so dong');
assert(all(ismember({'file', 'path', 'nfiq2', 'status'}, T_nfiq.Properties.VariableNames)), ...
    'runNFIQ2Batch: thieu cot bat buoc');
assert(exist(outNfiqCsv, 'file') == 2, ...
    'runNFIQ2Batch: khong xuat duoc file CSV ket qua');

%% 6. Test evalStats (mean +- std va kiem dinh Wilcoxon / paired t-test)
rec = struct('image', {}, 'noise', {}, 'level', {}, 'filter', {}, ...
             'psnr', {}, 'ssim', {}, 'P', {}, 'R', {}, 'F1', {}, ...
             'F1type', {}, 'nfiq2', {}, 'time', {});
rng(2026, 'twister');
for i = 1:10
    iname = sprintf('101_%d.tif', i);
    rec(end+1) = struct('image', iname, 'noise', 'awgn', 'level', 1, 'filter', 'none', ...
        'psnr', 21.0 + 0.5*randn, 'ssim', 0.65 + 0.02*randn, 'P', 0.50, 'R', 0.52, ...
        'F1', 0.51 + 0.02*randn, 'F1type', 0.45, 'nfiq2', 35 + 2*randn, 'time', 0.001); %#ok<AGROW>
    rec(end+1) = struct('image', iname, 'noise', 'awgn', 'level', 1, 'filter', 'firw', ...
        'psnr', 27.5 + 0.5*randn, 'ssim', 0.85 + 0.02*randn, 'P', 0.80, 'R', 0.82, ...
        'F1', 0.81 + 0.02*randn, 'F1type', 0.75, 'nfiq2', 60 + 2*randn, 'time', 0.120); %#ok<AGROW>
end

stats = evalStats(rec);
assert(istable(stats.summary) && height(stats.summary) == 2, ...
    'evalStats: bang summary sai kich thuoc');
assert(istable(stats.overall) && height(stats.overall) == 2, ...
    'evalStats: bang overall sai kich thuoc');
assert(istable(stats.paired) && ~isempty(stats.paired), ...
    'evalStats: bang kiem dinh cap paired bi rong');

idxPsnrAll = strcmp(stats.paired.metric, 'psnr') & strcmp(stats.paired.noise, 'ALL');
assert(any(idxPsnrAll) && stats.paired.pWilcoxon(idxPsnrAll) < 0.01 && ...
       stats.paired.pTtest(idxPsnrAll) < 0.01 && stats.paired.sigWilcoxon(idxPsnrAll), ...
    'evalStats: kiem dinh Wilcoxon/t-test sai khi chenh lech ro ret');

%% 7. Test checkCleanPipeline (do on dinh minutiae & suy giam tren anh sach)
cfgClean = struct();
cfgClean.paths.raw = tmpDir;
cfgClean.data.lists.tuning = listCsv;
cfgClean.prep   = struct('normalize', false, 'meanTarget', 0.5, 'stdTarget', 0.2);
cfgClean.mask   = struct('blockSize', 16, 'stdThresh', 0.065);
cfgClean.orient = struct('blockSize', 16, 'smoothFactor', 1.5, 'outputIsRidgeDir', true);
cfgClean.freq   = struct('default', 1/9, 'range', [1/15, 1/5]);
cfgClean.filters.mean = struct('kernelSize', 5);
cfgClean.post   = postParams;
cfgClean.eval.match    = matchParams;
cfgClean.eval.useNFIQ2 = false;
cfgClean.eval.nfiq2    = nfiqParams;
cfgClean.run.imageSet  = 'tuning';
cfgClean.run.maxImages = 2;
cfgClean.run.filters   = {'mean'};

repClean = checkCleanPipeline({I_syn}, cfgClean);
assert(istable(repClean.stability) && height(repClean.stability) == 1, ...
    'checkCleanPipeline: thieu ket qua stability');
assert(abs(repClean.stability.selfF1(1) - 1) < 1e-6, ...
    'checkCleanPipeline: selfF1 tren anh sach phai bang 1');
assert(istable(repClean.degradation) && height(repClean.degradation) == 1, ...
    'checkCleanPipeline: thieu ket qua degradation');

%% 8. Test plotEvalResults (xuat bieu do & bang pivot M3 o che do an)
plotOutDir = fullfile(tmpDir, 'M3_out');
figsBefore = findall(0, 'Type', 'figure');
outPlot = plotEvalResults(rec, struct('outDir', plotOutDir, 'visible', 'off'));
figsAfter = findall(0, 'Type', 'figure');
close(setdiff(figsAfter, figsBefore)); % dong cac figure an sau khi luu

assert(~isempty(outPlot.figFiles) && all(cellfun(@(p) exist(p, 'file') == 2, outPlot.figFiles)), ...
    'plotEvalResults: chua luu du cac file bieu do PNG');
assert(~isempty(outPlot.tableFiles) && all(cellfun(@(p) exist(p, 'file') == 2, outPlot.tableFiles)), ...
    'plotEvalResults: chua luu du cac file bang CSV');

fprintf('PASS: test_eval (tat ca 8 bai kiem thu A8 dat yeu cau)\n');
