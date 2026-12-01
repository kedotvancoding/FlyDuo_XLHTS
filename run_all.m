function results = run_all(stage)
%RUN_ALL  Chạy tích hợp toàn bộ pipeline FlyDuo (A1).
%
%   >> run_all             % stage 'M1' (mặc định): baseline + nhiễu bản 1, trên tập tuning
%   >> run_all('M2')       % thêm FIR-W / Gabor / STFT, đủ loại nhiễu, trên tập tuning
%   >> run_all('FINAL')    % tập test; CHỈ chạy sau khi đóng băng config (tag Git 'freeze')
%   >> R = run_all('M1');  % R.rec = bảng thô (struct array), R.summary = bảng tóm tắt
%
% Chuỗi: ảnh sạch -> chuẩn hóa -> ROI -> nhiễu (seed cố định) -> hướng/tần số ->
%        lọc -> hậu xử lý (minutiae) -> đánh giá -> bảng kết quả.
% Đầu ra trong results/<stage>/:
%   raw_results.csv      mỗi dòng = 1 (ảnh, nhiễu, mức, bộ lọc)
%   baseline_table.csv   (stage M1)  hoặc  summary_table.csv (M2, FINAL)
%   run_log.txt          log đầy đủ của lần chạy
%
% Cơ chế STUB: mô-đun nào chưa có file HÀM thật trong src/ (đúng tên) thì dùng hàm
% thay thế ở cuối file này; khi thả file thật vào là tự dùng. Bộ lọc còn là stub được
% gắn hậu tố _STUB trong bảng để không bị nhầm là kết quả thật.
%
% Adapter (xử lý lệch chữ ký giữa các mô-đun; xem docs/INTEGRATION_NOTES.md):
%   - estOrient : nhận cả bản (I,mask,params) lẫn bản (I,mask,blockSize,factor) của A4;
%                 đổi hướng vân (cộng pi/2) về hướng chuẩn CONVENTIONS mục 2.
%   - addNoise  : sinh qua genNoisyBank (giá trị mức thật lấy từ cfg.noise.*).
%   - prepImage / roiMask: tự cắt bớt đối số thừa nếu bản của A2 có ít đối số hơn.
%
% Chỉ cần MATLAB + Image Processing Toolbox (+ Signal Processing Toolbox cho tests/).

if nargin < 1 || isempty(stage), stage = 'M1'; end
stage = char(stage);

%% 0. Khởi tạo
rootDir = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(rootDir, 'src')));
addpath(fullfile(rootDir, 'config'));
cfg = config(stage);

outDir = cfg.run.outDir;
if ~exist(outDir, 'dir'), mkdir(outDir); end
logFile = fullfile(outDir, 'run_log.txt');
if exist(logFile, 'file'), delete(logFile); end
diary(logFile);
diaryGuard = onCleanup(@() diary('off')); %#ok<NASGU>
tStart = tic;

fprintf('=== FlyDuo run_all | stage %s | %s ===\n', stage, datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('MATLAB/Octave %s | seed %d | tập ảnh: %s\n', version, cfg.seed, cfg.run.imageSet);

% Gắn từng mô-đun: file hàm thật nếu có, không thì stub
M.prepImage     = pick('prepImage',     @stub_prepImage);
M.roiMask       = pick('roiMask',       @stub_roiMask);
M.genNoisyBank  = pick('genNoisyBank',  @stub_genNoisyBank);
M.estOrient     = pick('estOrient',     @stub_estOrient);
M.estFreq       = pick('estFreq',       @stub_estFreq);
M.postprocess   = pick('postprocess',   @stub_postprocess);
M.matchMinutiae = pick('matchMinutiae', @stub_matchMinutiae);
M.evalQuality   = pick('evalQuality',   @stub_evalQuality);
M.runNFIQ2      = pick('runNFIQ2',      @stub_runNFIQ2);
fmap = filterMap();

fprintf('\n--- Trạng thái mô-đun (STUB = chưa có file hàm thật trong src/) ---\n');
mods = fieldnames(M);
for k = 1:numel(mods)
    fprintf('  %-20s %s\n', mods{k}, tern(isStub(M.(mods{k})), 'STUB', 'ok'));
end
for k = 1:numel(cfg.run.filters)
    fprintf('  %-20s %s\n', ['filter:' cfg.run.filters{k}], ...
        tern(isStub(fmap.(cfg.run.filters{k})), 'STUB', 'ok'));
end

% Gabor: dựng ngân hàng kernel MỘT lần rồi truyền qua params.bank (nhanh hơn nhiều)
if any(strcmp(cfg.run.filters, 'gabor')) && ~isStub(fmap.gabor) ...
        && exist('gaborBank', 'file') == 2
    cfg.filters.gabor.bank = gaborBank(cfg.filters.gabor);
end

%% 1. Ảnh sạch
imgs = loadImageList(cfg, M.prepImage);
nImg = numel(imgs);
noiseTypes = cfg.run.noiseTypes;
filterNames = ['none', cfg.run.filters];            % 'none' = mốc không lọc
filterLabel = filterNames;
for f = 2:numel(filterNames)
    if isStub(fmap.(filterNames{f})), filterLabel{f} = [filterNames{f} '_STUB']; end
end
fprintf('\nSố ảnh: %d | loại nhiễu: %s | bộ lọc: %s\n', nImg, ...
    strjoin(noiseTypes, ','), strjoin(filterLabel, ','));

%% 2. Vòng lặp chính: ảnh x nhiễu x mức x bộ lọc
mI = cfg.eval.match; mI.useType = false;            % khớp bỏ qua loại minutiae
mT = cfg.eval.match; mT.useType = true;             % khớp có xét loại
rec = struct('image', {}, 'noise', {}, 'level', {}, 'filter', {}, 'psnr', {}, ...
             'ssim', {}, 'P', {}, 'R', {}, 'F1', {}, 'F1type', {}, 'nfiq2', {}, 'time', {});

for i = 1:nImg
    clean = imgs(i).I;
    mask  = callFirst(M.roiMask, clean, cfg.mask);
    mask  = logical(mask);
    if ~isequal(size(mask), size(clean)) || ~any(mask(:)), mask = true(size(clean)); end
    minuRef = callFirst(M.postprocess, clean, mask, cfg.post);
    if cfg.run.oracleOrient
        thetaOr = getOrient(M.estOrient, clean, mask, cfg);
        freqOr  = getFreq(M.estFreq, clean, mask, thetaOr, cfg);
    end
    fprintf('[%d/%d] %s | ROI %.0f%% | %d minutiae chuẩn\n', i, nImg, imgs(i).name, ...
        100*mean(mask(:)), size(minuRef, 1));

    bank = makeBank(M.genNoisyBank, clean, imgs(i).name, cfg, noiseTypes, i);

    for b = 1:numel(bank)
        noisy = bank(b).img;
        ntype = bank(b).type;
        lv    = bank(b).levelIdx;
        if cfg.run.oracleOrient
            theta = thetaOr;  freq = freqOr;
        else
            theta = getOrient(M.estOrient, noisy, mask, cfg);
            freq  = getFreq(M.estFreq, noisy, mask, theta, cfg);
        end

        for f = 1:numel(filterNames)
            fname = filterNames{f};
            if strcmp(fname, 'none')
                tic; Ienh = noisy; dt = toc;
            else
                fh = fmap.(fname);
                tic; Ienh = fh(noisy, mask, theta, freq, cfg.filters.(fname)); dt = toc;
            end
            Ienh = checkOutput(Ienh, noisy, fname);

            q = M.evalQuality(Ienh, clean, mask);
            minuEnh = callFirst(M.postprocess, Ienh, mask, cfg.post);
            [P, R, F1]  = M.matchMinutiae(minuEnh, minuRef, mI);
            [~, ~, F1t] = M.matchMinutiae(minuEnh, minuRef, mT);
            nf = NaN;
            if cfg.eval.useNFIQ2, nf = M.runNFIQ2(Ienh, cfg.eval.nfiq2); end

            rec(end+1) = struct('image', imgs(i).name, 'noise', ntype, 'level', lv, ...
                'filter', filterLabel{f}, 'psnr', q.psnr, 'ssim', q.ssim, 'P', P, 'R', R, ...
                'F1', F1, 'F1type', F1t, 'nfiq2', nf, 'time', dt); %#ok<AGROW>
        end
    end
end

%% 3. Bảng kết quả
writeRaw(fullfile(outDir, 'raw_results.csv'), rec);
S = summarize(rec, filterLabel, noiseTypes);
tableName = 'summary_table.csv';
if strcmp(stage, 'M1'), tableName = 'baseline_table.csv'; end
writeSummary(fullfile(outDir, tableName), S);
printSummary(S);

fprintf('\nXong sau %.1f s | %d dòng kết quả | %s\n', toc(tStart), numel(rec), outDir);
if strcmp(stage, 'M1')
    fprintf('Nếu pipeline ổn (không còn STUB ngoài ý muốn): git tag M1\n');
end
if nargout > 0
    results = struct('rec', rec, 'summary', S, 'cfg', cfg, 'outDir', outDir);
end
end

%% ===================== Gắn mô-đun =====================
function fh = pick(name, stubHandle)
% File HÀM thật trên path thì dùng, không thì dùng stub.
% (File chỉ có "clc; clear; close all;" là script, không phải hàm -> vẫn dùng stub.)
if isFunctionFile(name), fh = str2func(name); else, fh = stubHandle; end
end

function tf = isFunctionFile(name)
% Dòng mã đầu tiên (bỏ trống/comment) phải bắt đầu bằng 'function'. Không thực thi file.
tf = false;
p = which(name);
if isempty(p) || exist(p, 'file') ~= 2, return; end
fid = fopen(p, 'r');
if fid < 0, return; end
cleaner = onCleanup(@() fclose(fid)); %#ok<NASGU>
while true
    ln = fgetl(fid);
    if ~ischar(ln), return; end
    ln = strtrim(strrep(ln, char([239 187 191]), ''));     % bỏ BOM UTF-8 nếu có
    if isempty(ln) || ln(1) == '%' || ln(1) == '#', continue; end
    tf = strncmp(ln, 'function', 8);
    return;
end
end

function tf = isStub(fh)
tf = strncmp(func2str(fh), 'stub_', 5);
end

function m = filterMap()
% Tên bộ lọc -> function handle (file thật hoặc stub).
% Thêm bộ lọc mới: thêm 1 dòng ở đây + cfg.filters.<tên> trong config.m.
% Chữ ký: I_enh = filterX(I, mask, theta, freq, params)
names = struct('mean','filterMean', 'gauss','filterGauss', 'median','filterMedian', ...
               'wiener','filterWiener', 'butter','filterButter', 'notch','filterNotch', ...
               'firw','filterFIRW', 'gabor','filterGabor', 'stft','filterSTFT');
f = fieldnames(names);
for k = 1:numel(f)
    m.(f{k}) = pick(names.(f{k}), @stub_filter);
end
end

function s = tern(c, a, b)
if c, s = a; else, s = b; end
end

%% ===================== Adapter =====================
function varargout = callFirst(fh, varargin)
% Gọi fh với số đối số không vượt quá số đối số nó nhận; lấy 1 đầu ra đầu tiên.
args = varargin;
try
    n = nargin(fh);
    if n >= 0 && numel(args) > n, args = args(1:n); end
catch
end
[varargout{1:max(1, nargout)}] = fh(args{:});
end

function theta = getOrient(fh, I, mask, cfg)
% Trả theta theo CONVENTIONS mục 2 (vuông góc vân, [0, pi)), hợp lệ cho validateImageMask.
op = cfg.orient;
n = -1;
try n = nargin(fh); catch, end
if n == 4                                   % bản A4: estOrient(I, mask, blockSize, factor)
    theta = fh(I, mask, op.blockSize, op.smoothFactor);
else                                        % bản chuẩn: estOrient(I, mask, params)
    theta = fh(I, mask, op);
end
if ~isStub(fh) && op.outputIsRidgeDir       % A4 trả hướng VÂN (đã cộng pi/2) -> đổi về chuẩn
    theta = theta - pi/2;
end
theta = mod(theta, pi);
theta(~isfinite(theta) | theta >= pi) = 0;  % mod có thể trả đúng pi do làm tròn
end

function freq = getFreq(fh, I, mask, theta, cfg)
freq = callFirst(fh, I, mask, theta, cfg.freq);
fr = cfg.freq.range;
freq(~isfinite(freq)) = cfg.freq.default;
freq = min(max(freq, fr(1)), fr(2));
end

function bank = makeBank(fh, clean, name, cfg, types, imgIdx)
% Bộ ảnh nhiễu của 1 ảnh sạch. Thật: genNoisyBank của A3 (seed theo ảnh/loại/mức).
if isStub(fh)
    bank = fh(clean, name, cfg, types, imgIdx);
else
    bank = fh(clean, name, cfg, types);
end
end

function Ienh = checkOutput(Ienh, I, fname)
% Kiểm tra bộ lọc đúng hợp đồng (CONVENTIONS mục 3) rồi cắt về [0,1].
if ~isequal(size(Ienh), size(I))
    error('run_all:badSize', 'Bộ lọc %s trả sai kích thước', fname);
end
if ~isa(Ienh, 'double') || any(isnan(Ienh(:)))
    error('run_all:badValue', 'Bộ lọc %s trả về kiểu không phải double hoặc có NaN', fname);
end
Ienh = min(max(Ienh, 0), 1);
end

%% ===================== Dữ liệu =====================
function imgs = loadImageList(cfg, prepFn)
% Đọc danh sách ảnh (cột 'file' hoặc 'name' trong CSV), tìm ảnh trong data/raw (kể cả thư mục con).
imgs = struct('name', {}, 'I', {});
listFile = cfg.data.lists.(cfg.run.imageSet);
files = readList(listFile);
n = min(numel(files), cfg.run.maxImages);
for k = 1:n
    p = findImage(cfg.paths.raw, files{k});
    if isempty(p)
        warning('run_all:missing', 'Không thấy ảnh: %s (tìm trong %s)', files{k}, cfg.paths.raw);
        continue;
    end
    I = callFirst(prepFn, p, cfg.prep);
    if ~isa(I, 'double') || min(I(:)) < 0 || max(I(:)) > 1
        error('run_all:badPrep', 'prepImage phải trả ảnh double thang [0,1] (ảnh %s)', files{k});
    end
    imgs(end+1).name = files{k}; %#ok<AGROW>
    imgs(end).I = I;
end
if isempty(imgs)
    if ~cfg.run.useDummyIfNoData
        error('run_all:nodata', 'Không có ảnh nào. Kiểm tra data/raw và %s', listFile);
    end
    warning('run_all:dummy', ...
        '*** CHƯA CÓ DỮ LIỆU THẬT: dùng ảnh vân GIẢ để chạy thử pipeline (kết quả KHÔNG dùng được). ***');
    for k = 1:min(3, cfg.run.maxImages)
        imgs(end+1).name = sprintf('dummy_%d', k); %#ok<AGROW>
        imgs(end).I = makeDummyClean(k);
    end
end
end

function files = readList(listFile)
files = {};
if ~exist(listFile, 'file'), return; end
txt = fileread(listFile);
txt = strrep(txt, char(13), '');
lines = strsplit(txt, char(10));
lines = lines(~cellfun(@(s) isempty(strtrim(s)), lines));
if numel(lines) < 2, return; end
hdr = lower(strtrim(strsplit(lines{1}, ',', 'CollapseDelimiters', false)));
col = [];
for c = 1:numel(hdr)
    if ~isempty(strfind(hdr{c}, 'file')) || ~isempty(strfind(hdr{c}, 'name')) %#ok<STREMP>
        col = c; break;
    end
end
if isempty(col)
    error('run_all:list', '%s phải có cột "file" (hoặc "name")', listFile);
end
for k = 2:numel(lines)
    parts = strsplit(lines{k}, ',', 'CollapseDelimiters', false);
    if numel(parts) >= col
        s = strtrim(strrep(parts{col}, '"', ''));
        if ~isempty(s), files{end+1} = s; end %#ok<AGROW>
    end
end
end

function p = findImage(rawDir, name)
% Tìm 'name' trong data/raw và mọi thư mục con (zip có thể được giải nén thành data/raw/DB4_B/...)
p = '';
dirs = strsplit(genpath(rawDir), pathsep);
for k = 1:numel(dirs)
    if isempty(dirs{k}), continue; end
    q = fullfile(dirs{k}, name);
    if exist(q, 'file') == 2, p = q; return; end
end
end

function I = makeDummyClean(k)
% Ảnh vân giả 256x256, chu kỳ ~9 px (chỉ dùng khi chưa có dữ liệu thật).
[X, Y] = meshgrid(1:256, 1:256);
r = sqrt((X-128).^2 + ((Y-150-5*k)/1.4).^2);
I = 0.5 + 0.45*cos(2*pi*r/9 + 0.8*sin(X/37 + k));
I = min(max(I, 0), 1);
end

%% ===================== Bảng kết quả =====================
function writeRaw(fn, rec)
fid = fopen(fn, 'w');
cl = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid, 'image,noise,level,filter,psnr,ssim,P,R,F1,F1type,nfiq2,time\n');
for k = 1:numel(rec)
    r = rec(k);
    fprintf(fid, '%s,%s,%d,%s,%.6g,%.6g,%.6g,%.6g,%.6g,%.6g,%.6g,%.6g\n', ...
        r.image, r.noise, r.level, r.filter, r.psnr, r.ssim, r.P, r.R, r.F1, ...
        r.F1type, r.nfiq2, r.time);
end
end

function S = summarize(rec, filterLabel, noiseTypes)
% Trung bình và độ lệch chuẩn (theo ảnh) cho mỗi (bộ lọc, loại nhiễu, mức).
mets = {'psnr', 'ssim', 'P', 'R', 'F1', 'F1type', 'time'};
rows = struct('filter', {}, 'noise', {}, 'level', {}, 'n', {}, 'm', {}, 's', {});
fl = {rec.filter};  nz = {rec.noise};  lv = [rec.level];
for f = 1:numel(filterLabel)
    for t = 1:numel(noiseTypes)
        sel = strcmp(fl, filterLabel{f}) & strcmp(nz, noiseTypes{t});
        levels = unique(lv(sel));
        for l = levels(:)'
            idx = find(sel & lv == l);
            m = zeros(1, numel(mets));  s = m;
            for q = 1:numel(mets)
                v = [rec(idx).(mets{q})];
                v = v(~isnan(v));
                if isempty(v)
                    m(q) = NaN;  s(q) = NaN;
                else
                    m(q) = mean(v);
                    if numel(v) > 1, s(q) = std(v); else, s(q) = 0; end
                end
            end
            rows(end+1) = struct('filter', filterLabel{f}, 'noise', noiseTypes{t}, ...
                'level', l, 'n', numel(idx), 'm', m, 's', s); %#ok<AGROW>
        end
    end
end
S.rows = rows;
S.mets = mets;
end

function writeSummary(fn, S)
fid = fopen(fn, 'w');
cl = onCleanup(@() fclose(fid)); %#ok<NASGU>
hdr = 'filter,noise,level,n';
for q = 1:numel(S.mets)
    hdr = [hdr, sprintf(',mean_%s,std_%s', S.mets{q}, S.mets{q})]; %#ok<AGROW>
end
fprintf(fid, '%s\n', hdr);
for k = 1:numel(S.rows)
    r = S.rows(k);
    fprintf(fid, '%s,%s,%d,%d', r.filter, r.noise, r.level, r.n);
    for q = 1:numel(S.mets), fprintf(fid, ',%.6g,%.6g', r.m(q), r.s(q)); end
    fprintf(fid, '\n');
end
end

function printSummary(S)
fprintf('\n--- Tóm tắt (trung bình theo ảnh; PSNR dB | SSIM | F1 minutiae) ---\n');
fprintf('%-14s %-11s %-3s %-3s %8s %7s %7s\n', 'filter', 'noise', 'lv', 'n', 'PSNR', 'SSIM', 'F1');
for k = 1:numel(S.rows)
    r = S.rows(k);
    fprintf('%-14s %-11s %-3d %-3d %8.2f %7.3f %7.3f\n', r.filter, r.noise, r.level, r.n, ...
        r.m(1), r.m(2), r.m(5));
end
end

%% ===================== STUB (thay bằng file thật trong src/) =====================
function I = stub_prepImage(src, params)             % A2: src = đường dẫn hoặc ma trận
if ischar(src) || isstring(src), I = imread(char(src)); else, I = src; end
if size(I, 3) == 3, I = rgb2gray(I); end
I = im2double(I);
if nargin >= 2 && isstruct(params) && isfield(params, 'normalize') && params.normalize
    % ROI thô (độ lệch chuẩn cục bộ, ngưỡng Otsu) -> chuẩn hóa mean/std trong ROI
    s = localStd(I, 16);
    sn = (s - min(s(:))) / max(max(s(:)) - min(s(:)), eps);
    rough = sn > graythresh(sn);
    if nnz(rough) < 0.05 * numel(I), rough = true(size(I)); end
    m = mean(I(rough));  sd = std(I(rough));
    if sd < eps, sd = 1; end
    I = params.meanTarget + params.stdTarget * (I - m) / sd;
    I = min(max(I, 0), 1);
end
end

function mask = stub_roiMask(I, params)              % A2
w = 16;  th = 0.10;
if nargin >= 2 && isstruct(params)
    if isfield(params, 'blockSize'), w = params.blockSize; end
    if isfield(params, 'stdThresh'), th = params.stdThresh; end
end
mask = localStd(I, w) > th;
mask = imclose(mask, diskSE(round(w/2)));
mask = imfill(mask, 'holes');
mask = imopen(mask, diskSE(4));
L = bwlabel(mask);
if max(L(:)) > 1                                      % giữ thành phần lớn nhất
    cnt = accumarray(L(L > 0), 1);
    [~, big] = max(cnt);
    mask = (L == big);
end
mask = imerode(mask, diskSE(4));
if ~any(mask(:)), mask = true(size(I)); end
end

function se = diskSE(r)
% Phần tử cấu trúc hình đĩa bán kính r (ma trận logical, dùng được trực tiếp với imopen/imclose/imerode)
[x, y] = meshgrid(-r:r);
se = (x.^2 + y.^2) <= r^2;
end

function s = localStd(I, w)
k = ones(w) / (w*w);
m1 = imfilter(I, k, 'symmetric');
m2 = imfilter(I.^2, k, 'symmetric');
s = sqrt(max(m2 - m1.^2, 0));
end

function bank = stub_genNoisyBank(clean, ~, cfg, types, imgIdx)   % A3: nhiễu cộng đơn giản
bank = struct('image', {}, 'type', {}, 'levelIdx', {}, 'level', {}, 'seed', {}, 'img', {});
for t = 1:numel(types)
    ti = find(strcmp(cfg.noise.typesAll, types{t}), 1);
    for lv = 1:cfg.noise.nLevels
        sd = cfg.seedFor(imgIdx, ti, lv);
        prev = rng;  rng(sd, 'twister');
        In = min(max(clean + 0.05*lv*randn(size(clean)), 0), 1);
        rng(prev);
        bank(end+1) = struct('image', '', 'type', types{t}, 'levelIdx', lv, ...
            'level', 0.05*lv, 'seed', sd, 'img', In); %#ok<AGROW>
    end
end
end

function [theta, coh] = stub_estOrient(I, ~, ~)      % A4
theta = zeros(size(I));
coh   = ones(size(I));
end

function freq = stub_estFreq(I, ~, ~, params)        % A4
freq = params.default * ones(size(I));
end

function I_enh = stub_filter(I, ~, ~, ~, ~)          % A5/A6/A7: trả lại ảnh vào
I_enh = I;
end

function [minu, skel] = stub_postprocess(I, ~, ~)    % A8
minu = zeros(0, 4);
skel = false(size(I));
end

function [P, R, F1, nMatch] = stub_matchMinutiae(~, ~, ~)   % A8
P = NaN; R = NaN; F1 = NaN; nMatch = 0;
end

function q = stub_evalQuality(I_enh, I_ref, mask)    % A8: PSNR/SSIM thật, trong ROI
if nargin < 3 || isempty(mask), mask = true(size(I_ref)); end
mse = mean((I_enh(mask) - I_ref(mask)).^2);
q.psnr = 10*log10(1 / max(mse, eps));
[~, smap] = ssim(I_enh, I_ref);
q.ssim = mean(smap(mask));
end

function score = stub_runNFIQ2(~, ~)                 % A8
score = NaN;
end
