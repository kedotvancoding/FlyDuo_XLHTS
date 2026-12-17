function res = run_all(stage, maxImages)
% RUN_ALL  Chay suot pipeline: anh sach -> nhieu -> huong/tan so -> loc -> danh gia -> bang.
% Chu ky : res = run_all(stage, maxImages)
% Dau vao: stage     'M1' (mac dinh) | 'M2' | 'FINAL'   (xem cfg.stage trong config/config.m)
%          maxImages (tuy chon) gioi han so anh, vd run_all('M1', 2) de chay thu nhanh
% Dau ra : res.rec    struct array, moi phan tu = 1 lan loc (image, noise, level, filter, psnr, ...)
%          res.stage, res.outDir
%          File ghi ra results/<stage>/: raw_results.csv, baseline_table.csv, run_log.txt, demo_<stage>.png
% Quy tac: ham nao chua co file that thi dung stub_* o cuoi file nay (CONVENTIONS muc 6.4).
%          Tha file that vao src/ dung ten, dung chu ky la run_all tu dung.
%          Them bo loc moi: sua filterMap() o cuoi file + them cfg.filters.<ten> trong config.m.
% Nguoi phu trach: A1 (Hieu)

if nargin < 1 || isempty(stage), stage = 'M1'; end

%% 1. Duong dan va cau hinh
root = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg = config();

if ~isfield(cfg.stage, stage)
    error('run_all:stage', 'Stage "%s" khong co trong cfg.stage (M1, M2, FINAL).', stage);
end
S = cfg.stage.(stage);
if nargin >= 2 && ~isempty(maxImages), S.maxImages = maxImages; end
if strcmp(stage, 'FINAL') && ~cfg.frozen
    error('run_all:frozen', 'FINAL chi chay sau khi dong bang config: dat cfg.frozen = true va gan tag freeze.');
end

outDir = fullfile(cfg.paths.results, stage);
if ~exist(outDir, 'dir'), mkdir(outDir); end
logFile = fullfile(outDir, 'run_log.txt');
if exist(logFile, 'file'), delete(logFile); end
diary(logFile);
cleanupLog = onCleanup(@() diary('off'));

fprintf('=== run_all | stage %s | tap %s | %s ===\n', stage, S.imageSet, datestr(now));

%% 2. Chon ham that hay stub cho tung mo-dun
names = {'prepImage', 'roiMask', 'addNoise', 'estOrient', 'estFreq', ...
         'postprocess', 'matchMinutiae', 'evalQuality', 'runNFIQ2'};
stubs = {@stub_prepImage, @stub_roiMask, @stub_addNoise, @stub_estOrient, @stub_estFreq, ...
         @stub_postprocess, @stub_matchMinutiae, @stub_evalQuality, @stub_runNFIQ2};
fn = struct();
fprintf('\n%-16s %s\n', 'Mo-dun', 'Trang thai');
for k = 1:numel(names)
    [fn.(names{k}), status] = pickFunc(names{k}, stubs{k});
    fprintf('%-16s %s\n', names{k}, status);
end

% Gabor: dung san ngan hang kernel 1 lan cho nhanh (filterGabor se doc params.bank)
if fileKind('gaborBank') == 1
    cfg.filters.gabor.bank = gaborBank(cfg.filters.gabor);
end

map = filterMap();
nF = numel(S.filters);
filt = struct('name', {}, 'h', {}, 'params', {});
for k = 1:nF
    row = find(strcmp(map(:, 1), S.filters{k}));
    if isempty(row)
        error('run_all:filter', 'Bo loc "%s" chua co trong filterMap().', S.filters{k});
    end
    if fileKind(map{row, 2}) == 1
        h = map{row, 3};
        status = 'ok';
    else
        h = @stub_filter;
        status = 'STUB';
        if fileKind(map{row, 2}) == -1, status = 'STUB (file la script, xoa lenh truoc function)'; end
    end
    filt(k).name   = S.filters{k};
    filt(k).h      = h;
    filt(k).params = cfg.filters.(S.filters{k});
    fprintf('%-16s %s\n', map{row, 2}, status);
end

%% 3. Doc danh sach anh
files = readFileList(cfg.data.lists.(S.imageSet));
nImg = min(numel(files), S.maxImages);
for k = 1:nImg
    if exist(fullfile(cfg.paths.raw, files{k}), 'file') ~= 2
        error('run_all:img', 'Thieu anh trong data/raw: %s', files{k});
    end
end
if nImg == 0, error('run_all:list', 'Danh sach anh rong: %s', cfg.data.lists.(S.imageSet)); end
fprintf('\nSo anh: %d | loai nhieu: %s | bo loc: %s\n', nImg, strjoin(S.noise, ','), strjoin(S.filters, ','));

%% 4. Vong lap chinh: anh -> nhieu -> muc -> bo loc
rec = struct('image', {}, 'noise', {}, 'levelIdx', {}, 'level', {}, 'filter', {}, ...
             'psnr', {}, 'ssim', {}, 'P', {}, 'R', {}, 'F1', {}, 'F1type', {}, ...
             'nfiq2', {}, 'time', {});
n = 0;
nFail = 0;
demo = struct('clean', [], 'names', {{}}, 'imgs', {{}});
lvDemo = min(2, cfg.noise.nLevels);

for i = 1:nImg
    src = fullfile(cfg.paths.raw, files{i});
    if exist(src, 'file') ~= 2, error('run_all:img', 'Khong thay anh: %s', src); end
    fprintf('[%d/%d] %s\n', i, nImg, files{i});

    % anh sach: chuan hoa + ROI (mask tinh tu anh sach)
    img = imread(src);                                  % prepImage (A2) nhan ma tran anh, khong nhan duong dan
    if size(img, 3) == 3, img = rgb2gray(img); end
    I = callWithParams(fn.prepImage, img, cfg.prep);
    I = min(max(double(I), 0), 1);
    mask = logical(callWithParams(fn.roiMask, I, cfg.mask));
    if ~isequal(size(mask), size(I)), error('run_all:mask', 'mask va anh khac kich thuoc.'); end

    % huong/tan so tu anh sach (oracle) va minutiae chuan
    [thetaOr, freqOr] = getMaps(fn, I, mask, cfg);
    minuRef = fn.postprocess(I, mask, cfg.post);

    for t = 1:numel(S.noise)
        type = S.noise{t};
        typeIdx = find(strcmp(cfg.noise.typesAll, type));
        levels = cfg.noise.(type).levels;
        for lv = 1:cfg.noise.nLevels
            seed = cfg.seedFor(i, typeIdx, lv);
            In = fn.addNoise(I, type, levels(lv), seed, noiseOpts(cfg, type, lv));
            In = min(max(double(In), 0), 1);

            if cfg.run.oracle
                theta = thetaOr;  freq = freqOr;
            else
                [theta, freq] = getMaps(fn, In, mask, cfg);
            end

            isDemo = (i == 1 && t == 1 && lv == lvDemo);
            if isDemo
                demo.clean = I;
                demo.names = {'noisy'};
                demo.imgs  = {In};
            end

            % f = 0: anh nhieu chua loc (moc so sanh); f >= 1: tung bo loc
            for f = 0:nF
                if f == 0
                    fname = 'noisy';
                    Ie = In;
                    tSec = 0;
                else
                    fname = filt(f).name;
                    try
                        tic;
                        Ie = double(filt(f).h(In, mask, theta, freq, filt(f).params));
                        if any(strcmp(fname, {'firw', 'gabor', 'stft'}))
                            Ie = matchStats(Ie, mask, cfg.prep.TargetMean, cfg.prep.TargetStd);
                        end
                        tSec = toc;
                        if ~isequal(size(Ie), size(In)) || any(~isfinite(Ie(:)))
                            error('run_all:output', 'Dau ra sai kich thuoc hoac co NaN/Inf.');
                        end
                        Ie = min(max(Ie, 0), 1);
                    catch err
                        fprintf('  ! %s loi o %s %s muc %d: %s\n', fname, files{i}, type, lv, err.message);
                        nFail = nFail + 1;
                        Ie = [];
                        tSec = NaN;
                    end
                end

                sc = scoreOne(fn, cfg, Ie, I, mask, minuRef);
                n = n + 1;
                rec(n).image    = files{i};
                rec(n).noise    = type;
                rec(n).levelIdx = lv;
                rec(n).level    = levels(lv);
                rec(n).filter   = fname;
                rec(n).psnr     = sc.psnr;
                rec(n).ssim     = sc.ssim;
                rec(n).P        = sc.P;
                rec(n).R        = sc.R;
                rec(n).F1       = sc.F1;
                rec(n).F1type   = sc.F1type;
                rec(n).nfiq2    = sc.nfiq2;
                rec(n).time     = tSec;

                if isDemo && f >= 1
                    demo.names{end+1} = fname;
                    if isempty(Ie), Ie = zeros(size(I)); end
                    demo.imgs{end+1} = Ie;
                end
            end
        end
    end
end
fprintf('\nXong %d luot danh gia, %d luot loc bi loi.\n', n, nFail);

%% 5. Ghi bang ket qua
% 5.1 raw_results.csv (A8 dung cho evalStats / plotEvalResults)
rawFile = fullfile(outDir, 'raw_results.csv');
fid = fopen(rawFile, 'w');
fprintf(fid, 'image,noise,levelIdx,level,filter,psnr,ssim,P,R,F1,F1type,nfiq2,time\n');
for k = 1:n
    fprintf(fid, '%s,%s,%d,%g,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.2f,%.4f\n', ...
        rec(k).image, rec(k).noise, rec(k).levelIdx, rec(k).level, rec(k).filter, ...
        rec(k).psnr, rec(k).ssim, rec(k).P, rec(k).R, rec(k).F1, rec(k).F1type, ...
        rec(k).nfiq2, rec(k).time);
end
fclose(fid);

% 5.2 baseline_table.csv: trung binh +- std theo (loai nhieu, muc, bo loc)
tabFile = fullfile(outDir, 'baseline_table.csv');
fid = fopen(tabFile, 'w');
fprintf(fid, 'noise,level,filter,n,psnr,psnr_std,ssim,ssim_std,P,R,F1,F1_std,time_s\n');
allNames = [{'noisy'}, S.filters];
for t = 1:numel(S.noise)
    for lv = 1:cfg.noise.nLevels
        for f = 1:numel(allNames)
            idx = strcmp({rec.noise}, S.noise{t}) & [rec.levelIdx] == lv & strcmp({rec.filter}, allNames{f});
            if ~any(idx), continue; end
            r = rec(idx);
            [mPsnr, sPsnr] = meanStd([r.psnr]);
            [mSsim, sSsim] = meanStd([r.ssim]);
            [mP, ~]  = meanStd([r.P]);
            [mR, ~]  = meanStd([r.R]);
            [mF1, sF1] = meanStd([r.F1]);
            [mT, ~]  = meanStd([r.time]);
            fprintf(fid, '%s,%g,%s,%d,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f\n', ...
                S.noise{t}, cfg.noise.(S.noise{t}).levels(lv), allNames{f}, sum(idx), ...
                mPsnr, sPsnr, mSsim, sSsim, mP, mR, mF1, sF1, mT);
        end
    end
end
fclose(fid);

% 5.3 tom tat nhanh tren man hinh (trung binh moi bo loc tren moi loai/muc nhieu)
fprintf('\n%-10s %8s %8s %8s %10s\n', 'Bo loc', 'PSNR', 'SSIM', 'F1', 'time(s)');
for f = 1:numel(allNames)
    idx = strcmp({rec.filter}, allNames{f});
    fprintf('%-10s %8.2f %8.3f %8.3f %10.4f\n', allNames{f}, meanStd([rec(idx).psnr]), ...
        meanStd([rec(idx).ssim]), meanStd([rec(idx).F1]), meanStd([rec(idx).time]));
end

%% 6. Hinh truoc/sau (1 anh, loai nhieu dau tien, muc 2)
if ~isempty(demo.clean)
    figure('Position', [100 100 1100 700]);
    nPlot = numel(demo.names) + 1;
    nCol = 4;
    nRow = ceil(nPlot / nCol);
    subplot(nRow, nCol, 1);
    imshow(demo.clean);
    title('sach');
    for k = 1:numel(demo.names)
        subplot(nRow, nCol, k + 1);
        imshow(demo.imgs{k});
        title(demo.names{k});
    end
    sgtitle(sprintf('%s | %s muc %d | %s', stage, S.noise{1}, lvDemo, files{1}), 'Interpreter', 'none');
    saveas(gcf, fullfile(outDir, ['demo_' stage '.png']));
end

fprintf('\nDa ghi: %s\n        %s\n        %s\n', rawFile, tabFile, logFile);

res.rec = rec;
res.stage = stage;
res.outDir = outDir;
end


%% ================= HAM PHU =================

function [h, status] = pickFunc(name, stubHandle)
% Co file ham that thi dung, khong thi dung stub.
kind = fileKind(name);
if kind == 1
    h = str2func(name);
    status = 'ok';
    p = which(name);
    if isempty(strfind(p, [filesep 'src' filesep]))
        status = ['ok (CHU Y: dang dung file ngoai src/: ' p ')'];
    end
elseif kind == -1
    h = stubHandle;
    status = 'STUB (file la script: xoa lenh clc/clear truoc dong function)';
else
    h = stubHandle;
    status = 'STUB (chua co file)';
end
end

function kind = fileKind(name)
% 1 = file ham hop le | 0 = khong co file | -1 = co file nhung la script (lenh nam truoc function)
kind = 0;
if exist(name, 'file') ~= 2, return; end
p = which(name);
fid = fopen(p, 'r');
if fid < 0, return; end
kind = -1;
while true
    ln = fgetl(fid);
    if ~ischar(ln), break; end
    ln = strtrim(strrep(ln, char([239 187 191]), ''));    % bo BOM
    if isempty(ln) || ln(1) == '%', continue; end
    if strncmp(ln, 'function', 8), kind = 1; end
    break;
end
fclose(fid);
end

function out = callWithParams(h, first, params)
% Goi prepImage/roiMask: ham dang name-value (varargin) thi doi struct thanh cap ten-gia tri.
if nargin(h) < 0
    fields = fieldnames(params);
    args = cell(1, 2 * numel(fields));
    for k = 1:numel(fields)
        args{2*k - 1} = fields{k};
        args{2*k} = params.(fields{k});
    end
    out = h(first, args{:});
else
    out = h(first, params);
end
end

function [theta, freq] = getMaps(fn, I, mask, cfg)
[theta, ~] = fn.estOrient(I, mask, cfg.orient);
theta = mod(double(theta), pi);
theta(~isfinite(theta) | theta >= pi) = 0;

try
    freq = double(fn.estFreq(I, mask, theta, cfg.freq));
catch err
    fprintf('  ! estFreq loi: %s -> dung tan so mac dinh\n', err.message);
    freq = cfg.freq.default * ones(size(I));
end

freq(~isfinite(freq)) = cfg.freq.default;
freq = min(max(freq, cfg.freq.range(1)), cfg.freq.range(2));
end

function op = noiseOpts(cfg, type, lv)
% Tham so phu cho addNoise (blur: he so giam tuong phan; periodic: tan so, goc).
op = struct();
if strcmp(type, 'blur') && isfield(cfg.noise.blur, 'contrast')
    op.contrast = cfg.noise.blur.contrast(lv);
end
extra = {'fIn', 'fOut', 'angle', 'fc'};
for k = 1:numel(extra)
    if isfield(cfg.noise.(type), extra{k})
        op.(extra{k}) = cfg.noise.(type).(extra{k});
    end
end
end

function sc = scoreOne(fn, cfg, Ie, Iref, mask, minuRef)
% Cham 1 anh da loc: PSNR, SSIM, P/R/F1 minutiae, (NFIQ2). Ie rong (loc loi) -> tat ca NaN.
sc = struct('psnr', NaN, 'ssim', NaN, 'P', NaN, 'R', NaN, 'F1', NaN, 'F1type', NaN, 'nfiq2', NaN);
if isempty(Ie), return; end
q = fn.evalQuality(Ie, Iref, mask);
sc.psnr = q.psnr;
sc.ssim = q.ssim;
minu = fn.postprocess(Ie, mask, cfg.post);
[sc.P, sc.R, sc.F1] = fn.matchMinutiae(minu, minuRef, cfg.eval.match);
m2 = cfg.eval.match;
m2.useType = true;
[~, ~, sc.F1type] = fn.matchMinutiae(minu, minuRef, m2);
if cfg.eval.useNFIQ2
    sc.nfiq2 = fn.runNFIQ2(Ie, cfg.eval.nfiq2);
end
end

function [m, s] = meanStd(x)
% Trung binh va do lech chuan, bo qua NaN.
x = x(~isnan(x));
if isempty(x)
    m = NaN;  s = NaN;
else
    m = mean(x);  s = std(x);
end
end

function files = readFileList(listFile)
% Doc cot ten file trong data/lists/*.csv (bo qua dong ghi chu o dau file).
if exist(listFile, 'file') ~= 2, error('run_all:list', 'Khong thay file danh sach: %s', listFile); end
txt = fileread(listFile);
txt = strrep(txt, char(13), '');
txt = strrep(txt, char([239 187 191]), '');     % BOM
lines = strsplit(txt, char(10));
files = {};
start = 0;
for k = 1:numel(lines)
    parts = strsplit(lines{k}, ',');
    first = lower(strtrim(parts{1}));
    if any(strcmp(first, {'filename', 'file', 'name'}))
        start = k;
        break;
    end
end

if start == 0, error('run_all:list', 'Khong thay dong tieu de (filename/file/name) trong %s', listFile); end
for k = start+1:numel(lines)
    parts = strsplit(lines{k}, ',');
    s = strtrim(strrep(parts{1}, '"', ''));
    if ~isempty(s), files{end+1} = s; end %#ok<AGROW>
end
end

function map = filterMap()
% Bang bo loc: {ten trong cfg, ten file ham, handle goi theo chu ky chung}.
% Them bo loc moi = them 1 dong o day + them cfg.filters.<ten> trong config.m.
map = {
    'mean3',  'filterMean',   @(I,m,t,f,p) filterMean(I,m,t,f,p);
    'mean5',  'filterMean',   @(I,m,t,f,p) filterMean(I,m,t,f,p);
    'gauss',  'filterGauss',  @(I,m,t,f,p) filterGauss(I,m,t,f,p);
    'median', 'filterMedian', @(I,m,t,f,p) filterMedian(I,m,t,f,p);
    'wiener', 'filterWiener', @(I,m,t,f,p) filterWiener(I,m,t,f,p);
    'butter', 'filterButter', @(I,m,t,f,p) filterButter(I,m,t,f,p);
    'notch',  'filterNotch',  @(I,m,t,f,p) filterNotch(I,m,t,f,p);
    'firw',   'filterFIRW',   @(I,m,t,f,p) filterFIRW(I,m,t,f,p);
    'gabor',  'filterGabor',  @(I,m,t,f,p) filterGabor(I,m,t,f,p);
    'stft',   'filterSTFT',   @(I,m,t,f,p) filterSTFT(I,m,t,f,p);
};
end


%% ================= STUB (ham gia, chua co file that) =================
% Dung chu ky nhu CONVENTIONS muc 3. Ket qua cua stub KHONG co y nghia khoa hoc.

function I = stub_prepImage(src, params) %#ok<INUSD>
if ischar(src) || isstring(src), I = imread(char(src)); else, I = src; end
if size(I, 3) == 3, I = rgb2gray(I); end
I = im2double(I);
end

function mask = stub_roiMask(I, params) %#ok<INUSD>
mask = true(size(I));
end

function In = stub_addNoise(clean, type, level, seed, opts) %#ok<INUSD>
rng(seed, 'twister');
In = min(max(clean + level * randn(size(clean)), 0), 1);
end

function [theta, coh] = stub_estOrient(I, mask, params) %#ok<INUSD>
theta = zeros(size(I));
coh = ones(size(I));
end

function freq = stub_estFreq(I, mask, theta, params) %#ok<INUSD>
freq = params.default * ones(size(I));
end

function I_enh = stub_filter(I, mask, theta, freq, params) %#ok<INUSD>
I_enh = I;
end

function [minu, skel] = stub_postprocess(I, mask, params) %#ok<INUSD>
minu = zeros(0, 4);
skel = false(size(I));
end

function [P, R, F1, nMatch] = stub_matchMinutiae(minuTest, minuRef, params) %#ok<INUSD>
P = NaN;  R = NaN;  F1 = NaN;  nMatch = 0;
end

function q = stub_evalQuality(I_enh, I_ref, mask)
mse = mean((I_enh(mask) - I_ref(mask)).^2);
q.psnr = 10 * log10(1 / max(mse, eps));
q.ssim = NaN;
end

function score = stub_runNFIQ2(I, params) %#ok<INUSD>
score = NaN;
end
