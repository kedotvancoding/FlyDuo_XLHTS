function exp_stft_ablation(split, imgs)
% EXP_STFT_ABLATION  Ablation STFT: kich thuoc khoi W, buoc nhay, bac Butterworth.
% Nguoi phu trach: A7. Dat file trong thu muc experiments/.
% Chi de BAO CAO, khong dung ket qua tren test de doi config.
%
%   exp_stft_ablation                   chay 30 anh test
%   exp_stft_ablation('test', 1)        chay thu 1 anh
%   exp_stft_ablation('tuning')         cung luoi tren 10 anh tuning
%
% Ket qua: results/stft_ablation/<split>_XX.csv  (moi anh 1 file)
%          results/stft_ablation/summary_<split>.csv va summary_<split>_by_noise.csv
% Anh da co file CSV thi bo qua (muon chay lai thi xoa file do).

if nargin < 1, split = 'test'; end

%% 1. Duong dan va cau hinh
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg = config();
files = docDanhSach(cfg.data.lists.(split));
if nargin < 2, imgs = 1:numel(files); end
outDir = fullfile(root, 'results', 'stft_ablation');
if ~exist(outDir, 'dir'), mkdir(outDir); end

%% 2. Cac bien the: moi bien the chi doi 1 tham so so voi config
ten = {'base', 'W32', 'W48', 'step025', 'n2', 'n3', 'n4', 'n5', 'bw005', 'bw010'};
thamso = cell(1, numel(ten));
for k = 1:numel(ten), thamso{k} = cfg.filters.stft; end
thamso{2}.W = 32;
thamso{3}.W = 48;
thamso{4}.stepFrac = 0.25;
thamso{5}.n = 2;
thamso{6}.n = 3;
thamso{7}.n = 4;
thamso{8}.n = 5;
thamso{9}.bw = 0.05;      % them de giai thich anh huong cua bac n
thamso{10}.bw = 0.10;

%% 3. Vong lap: anh -> nhieu -> muc -> bien the
types = cfg.noise.typesGrid;
for i = imgs
    outFile = fullfile(outDir, sprintf('%s_%02d.csv', split, i));
    if exist(outFile, 'file')
        fprintf('[%d] da co %s, bo qua\n', i, outFile);
        continue;
    end

    % anh sach, giong het run_all
    img = imread(fullfile(cfg.paths.raw, files{i}));
    if size(img, 3) == 3, img = rgb2gray(img); end
    I = prepImage(img, 'Block', cfg.prep.Block, 'Method', cfg.prep.Method, ...
        'ThrRatio', cfg.prep.ThrRatio, 'TargetMean', cfg.prep.TargetMean, ...
        'TargetStd', cfg.prep.TargetStd);
    I = min(max(double(I), 0), 1);
    mask = logical(roiMask(I, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, ...
        'ThrRatio', cfg.mask.ThrRatio));
    ref = postprocess(I, mask, cfg.post);

    dong = '';
    for t = 1:numel(types)
        type = types{t};
        typeIdx = find(strcmp(cfg.noise.typesAll, type));
        for lv = 1:cfg.noise.nLevels
            op = struct();
            if strcmp(type, 'blur'), op.contrast = cfg.noise.blur.contrast(lv); end
            if strcmp(type, 'periodic')
                op.fIn = cfg.noise.periodic.fIn;
                op.fOut = cfg.noise.periodic.fOut;
                op.angle = cfg.noise.periodic.angle;
            end
            In = addNoise(I, type, cfg.noise.(type).levels(lv), cfg.seedFor(i, typeIdx, lv), op);
            In = min(max(double(In), 0), 1);

            % huong va tan so uoc luong tu anh nhieu
            theta = mod(double(estOrient(In, mask, cfg.orient)), pi);
            theta(~isfinite(theta) | theta >= pi) = 0;
            freq = double(estFreq(In, mask, theta, cfg.freq));
            freq(~isfinite(freq)) = cfg.freq.default;
            freq = min(max(freq, cfg.freq.range(1)), cfg.freq.range(2));

            for k = 0:numel(ten)          % k = 0: anh nhieu chua loc
                if k == 0
                    name = 'noisy';  E = In;  tg = 0;
                else
                    name = ten{k};
                    tic;
                    E = filterSTFT(In, mask, theta, freq, thamso{k});
                    E = matchStats(E, mask, cfg.prep.TargetMean, cfg.prep.TargetStd);
                    tg = toc;
                end
                q = evalQuality(E, I, mask);
                minu = postprocess(E, mask, cfg.post);
                [P, R, F1] = matchMinutiae(minu, ref, cfg.eval.match);
                dong = [dong sprintf('%s,%s,%d,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f\n', ...
                    files{i}, type, lv, name, q.psnr, q.ssim, P, R, F1, tg)];
            end
        end
        fprintf('[%d] %s: xong %s\n', i, files{i}, type);
    end

    fid = fopen(outFile, 'w');
    fprintf(fid, 'image,noise,level,variant,psnr,ssim,P,R,F1,time\n%s', dong);
    fclose(fid);
end

%% 4. Gop cac file da chay va tinh trung binh
ds = dir(fullfile(outDir, [split '_*.csv']));
noise = {};  variant = {};  val = [];
for i = 1:numel(ds)
    fid = fopen(fullfile(outDir, ds(i).name), 'r');
    C = textscan(fid, '%s %s %f %s %f %f %f %f %f %f', 'Delimiter', ',', 'HeaderLines', 1);
    fclose(fid);
    noise = [noise; C{2}];
    variant = [variant; C{4}];
    val = [val; [C{5:10}]];          % psnr ssim P R F1 time
end

tatca = [{'noisy'}, ten];
f1 = fopen(fullfile(outDir, ['summary_' split '.csv']), 'w');
f2 = fopen(fullfile(outDir, ['summary_' split '_by_noise.csv']), 'w');
fprintf(f1, 'variant,n,psnr,ssim,P,R,F1,time\n');
fprintf(f2, 'noise,variant,n,psnr,ssim,P,R,F1,time\n');
fprintf('\n%-8s %6s %7s %7s %7s %8s\n', 'variant', 'n', 'PSNR', 'SSIM', 'F1', 'time(s)');
for k = 1:numel(tatca)
    s = strcmp(variant, tatca{k});
    m = mean(val(s, :), 1);
    fprintf(f1, '%s,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f\n', tatca{k}, sum(s), m);
    fprintf('%-8s %6d %7.2f %7.3f %7.3f %8.3f\n', tatca{k}, sum(s), m(1), m(2), m(5), m(6));
    for t = 1:numel(types)
        s2 = s & strcmp(noise, types{t});
        fprintf(f2, '%s,%s,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f\n', types{t}, tatca{k}, sum(s2), mean(val(s2, :), 1));
    end
end
fclose(f1);
fclose(f2);

%% 5. Hinh quan sat ringing (anh dau tien, nhieu blur muc 2)
img = imread(fullfile(cfg.paths.raw, files{1}));
if size(img, 3) == 3, img = rgb2gray(img); end
I = prepImage(img, 'Block', cfg.prep.Block, 'Method', cfg.prep.Method, ...
    'ThrRatio', cfg.prep.ThrRatio, 'TargetMean', cfg.prep.TargetMean, 'TargetStd', cfg.prep.TargetStd);
mask = logical(roiMask(I, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, 'ThrRatio', cfg.mask.ThrRatio));
op.contrast = cfg.noise.blur.contrast(2);
In = addNoise(I, 'blur', cfg.noise.blur.levels(2), cfg.seedFor(1, 4, 2), op);
theta = mod(estOrient(In, mask, cfg.orient), pi);
freq = estFreq(In, mask, theta, cfg.freq);

chon = [1 2 3 5];                    % base (n=6, W=16), W32, W48, n2
figure('Position', [100 100 1200 700]);
subplot(2, 3, 1); imshow(I);  title('sach');
subplot(2, 3, 2); imshow(In); title('blur muc 2');
for j = 1:numel(chon)
    k = chon(j);
    E = filterSTFT(In, mask, theta, freq, thamso{k});
    subplot(2, 3, j + 2);
    imshow(matchStats(E, mask, cfg.prep.TargetMean, cfg.prep.TargetStd));
    title(ten{k});
end
saveas(gcf, fullfile(outDir, 'fig_ringing.png'));
end

function files = docDanhSach(listFile)
% Lay cot ten file trong data/lists/*.csv (bo cac dong ghi chu phia tren).
L = strsplit(strrep(fileread(listFile), char(13), ''), char(10));
files = {};
batdau = false;
for k = 1:numel(L)
    s = strsplit(L{k}, ',');
    s = strtrim(s{1});
    if batdau && ~isempty(s), files{end+1} = s; end
    if any(strcmpi(s, {'filename', 'file', 'name'})), batdau = true; end
end
end