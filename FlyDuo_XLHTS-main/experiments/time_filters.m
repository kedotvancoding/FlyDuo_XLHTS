% TIME_FILTERS  Do thoi gian chay tung bo loc va uoc luong thoi gian cua luoi chinh.
% Cach chay: mo MATLAB tai thu muc goc repo, go   time_filters
% Viec cua A1 (tuan 2, dot 1): "Do thoi gian chay tung bo loc, uoc luong luoi".
% Ket qua: in ra man hinh va ghi results/M2/timing_filters.csv

clear; clc;
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg = config();

filters = {'mean5', 'gauss', 'median', 'wiener', 'firw', 'gabor', 'stft'};
funcs   = {'filterMean', 'filterGauss', 'filterMedian', 'filterWiener', 'filterFIRW', 'filterGabor', 'filterSTFT'};
types   = cfg.noise.typesGrid;      % 6 loai nhieu cua luoi chinh
nImg    = 3;                        % so anh do thu (do lap lai nhieu hon thi chinh o day)
lv      = 2;                        % do thoi gian o muc nhieu giua

% Danh sach anh tuning
txt = fileread(cfg.data.lists.tuning);
lines = strsplit(strrep(txt, char(13), ''), char(10));
start = find(strncmp(lines, 'filename', 8), 1);
files = {};
for k = start+1:numel(lines)
    p = strsplit(lines{k}, ',');
    if ~isempty(strtrim(p{1})), files{end+1} = strtrim(p{1}); end
end

% Gabor: dung san ngan hang kernel (giong run_all)
cfg.filters.gabor.bank = gaborBank(cfg.filters.gabor);

T = zeros(nImg * numel(types), numel(filters));
row = 0;
for i = 1:nImg
    img = imread(fullfile(cfg.paths.raw, files{i}));
    if size(img, 3) == 3, img = rgb2gray(img); end
    I = prepImage(img, 'Block', cfg.prep.Block, 'Method', cfg.prep.Method, ...
                  'ThrRatio', cfg.prep.ThrRatio, 'TargetMean', cfg.prep.TargetMean, ...
                  'TargetStd', cfg.prep.TargetStd);
    I = min(max(double(I), 0), 1);
    mask = logical(roiMask(I, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, ...
                           'ThrRatio', cfg.mask.ThrRatio));
    for t = 1:numel(types)
        type = types{t};
        typeIdx = find(strcmp(cfg.noise.typesAll, type));
        levels = cfg.noise.(type).levels;
        op = struct();
        if strcmp(type, 'blur'), op.contrast = cfg.noise.blur.contrast(lv); end
        if strcmp(type, 'periodic')
            op.fIn = cfg.noise.periodic.fIn;  op.fOut = cfg.noise.periodic.fOut;
            op.angle = cfg.noise.periodic.angle;
        end
        In = addNoise(I, type, levels(lv), cfg.seedFor(i, typeIdx, lv), op);
        [theta, ~] = estOrient(In, mask, cfg.orient);
        theta = mod(double(theta), pi);
        freq = estFreq(In, mask, theta, cfg.freq);

        row = row + 1;
        for f = 1:numel(filters)
            name = filters{f};
            h = str2func(funcs{f});
            prm = cfg.filters.(name);
            tic;
            Ie = h(In, mask, theta, freq, prm); %#ok<NASGU>
            T(row, f) = toc;
        end
    end
    fprintf('Xong anh %d/%d (%s), size %dx%d\n', i, nImg, files{i}, size(I, 1), size(I, 2));
end

tMean = mean(T, 1);
fprintf('\n%-8s %12s\n', 'Bo loc', 'giay/lan loc');
for f = 1:numel(filters)
    fprintf('%-8s %12.4f\n', filters{f}, tMean(f));
end

% Uoc luong luoi: 6 nhieu x 3 muc x nAnh x (cac bo loc)
nNoise = numel(types);  nLevel = cfg.noise.nLevels;
fprintf('\nUoc luong thoi gian CHI RIENG phan loc (chua tinh danh gia minutiae):\n');
for nAnh = [10 30]
    tot = nNoise * nLevel * nAnh * sum(tMean);
    fprintf('  %2d anh: %d luot loc moi bo, tong %.1f phut\n', nAnh, nNoise * nLevel * nAnh, tot / 60);
end

outDir = fullfile(cfg.paths.results, 'M2');
if ~exist(outDir, 'dir'), mkdir(outDir); end
fid = fopen(fullfile(outDir, 'timing_filters.csv'), 'w');
fprintf(fid, 'filter,sec_per_call\n');
for f = 1:numel(filters)
    fprintf(fid, '%s,%.5f\n', filters{f}, tMean(f));
end
fclose(fid);
fprintf('Da ghi results/M2/timing_filters.csv\n');
