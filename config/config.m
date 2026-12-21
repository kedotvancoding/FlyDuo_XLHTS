function cfg = config()
% CONFIG  Tham so chung cua nhom FlyDuo (moi con so nam o day).
% Chu ky: cfg = config()
% Nguoi phu trach: A1 (Hieu). Muon doi tham so: sua file nay, bao ca nhom.
% Ablation: chi can sua field cua cfg (vd cfg.filters.firw.N = 15).

%% 1. Duong dan
root = fileparts(fileparts(mfilename('fullpath')));   % thu muc goc repo
cfg.paths.root    = root;
cfg.paths.raw     = fullfile(root, 'data', 'raw');
cfg.paths.results = fullfile(root, 'results');

cfg.data.lists.tuning = fullfile(root, 'data', 'lists', 'tuning.csv');
cfg.data.lists.test   = fullfile(root, 'data', 'lists', 'test.csv');

%% 2. Seed (CONVENTIONS muc 4)
baseSeed = 2024;
cfg.seed.base = baseSeed;
% seed = cfg.seedFor(imgIdx, typeIdx, level); typeIdx = vi tri trong typesAll
cfg.seedFor = @(imgIdx, typeIdx, level) baseSeed + 10000*imgIdx + 100*typeIdx + level;

%% 3. Chuan hoa anh va ROI (A2)  -- ten field = ten name-value cua prepImage/roiMask
cfg.prep = struct('Block', 16, 'Method', 'otsu', 'ThrRatio', 0.2, ...
                  'TargetMean', 0.5, 'TargetStd', 0.2);
cfg.mask = struct('Block', 16, 'Method', 'otsu', 'ThrRatio', 0.2);

%% 4. Nhieu (A3)
cfg.noise.typesV1   = {'awgn', 'saltpepper', 'speckle'};            % nhieu ban 1 (M1)
cfg.noise.typesGrid = {'awgn', 'saltpepper', 'speckle', ...
                       'blur', 'background', 'periodic'};           % 6 loai cua luoi chinh
cfg.noise.typesAll  = {'awgn', 'saltpepper', 'speckle', ...
                       'blur', 'background', 'periodic', 'dry'};    % thu tu nay dung cho typeIdx
cfg.noise.nLevels   = 3;
cfg.noise.baseSeed  = baseSeed;                                     % cho genNoisyBank

cfg.noise.awgn.levels       = [0.05 0.10 0.20];   % sigma
cfg.noise.saltpepper.levels = [0.02 0.05 0.10];   % ti le pixel
cfg.noise.speckle.levels    = [0.04 0.10 0.20];   % phuong sai
cfg.noise.blur.levels       = [1 2 3];            % sigma Gaussian (px)
cfg.noise.blur.contrast     = [0.85 0.70 0.55];   % he so giam tuong phan
cfg.noise.background.levels = [0.2 0.4 0.6];      % bien do
cfg.noise.periodic.levels   = [0.10 0.20 0.30];   % bien do moi song sin (A1 chot 8/12)
cfg.noise.periodic.fIn      = 0.11;               % trong vanh tan so van (~1/9)
cfg.noise.periodic.fOut     = 0.30;               % ngoai vanh
cfg.noise.periodic.angle    = pi/4;               % huong lan truyen cua song
cfg.noise.dry.levels        = [0.10 0.20 0.30];   % ti le mat na lam dut van (A1 chot 8/12)

%% 5. Huong va tan so (A4)
cfg.orient.blockSize   = 16;
cfg.orient.smoothSigma = 8;
cfg.freq.range   = [1/15, 1/5];    % chu ky/pixel (do tu du lieu, chinh khi A4 do xong)
cfg.freq.default = 1/9;
cfg.run.oracle   = false;          % true: huong/tan so lay tu anh sach (ablation)

%% 6. Bo loc (moi ten = 1 muc trong filterMap cua run_all.m)
% Baseline (A5, A7)
cfg.filters.mean3  = struct('kernelSize', 3);
cfg.filters.mean5  = struct('kernelSize', 5);
cfg.filters.mean   = cfg.filters.mean5;                 % ten ngan cho checkCleanPipeline cua A8
cfg.filters.gauss  = struct('kernelSize', 5, 'sigma', 1);
cfg.filters.median = struct('kernelSize', 3);
cfg.filters.wiener = struct('kernelSize', 5, 'noiseVariance', []);
cfg.filters.butter = struct('fc', 0.15, 'n', 4);        % thong thap toan cuc, fc chu ky/pixel, n = bac
% notch: dinh pho = vi tri song sin cua nhieu tuan hoan [fx fy] (chu ky/pixel); A3 cap, xem addNoise 'periodic'
pk = cfg.noise.periodic;
cfg.filters.notch  = struct('peaks', [pk.fIn*cos(pk.angle) pk.fIn*sin(pk.angle); pk.fOut*cos(pk.angle) pk.fOut*sin(pk.angle)], ...
                            'D0', 0.01, 'n', 2);

% 3 ho loc chinh
cfg.filters.firw  = struct('window', 'hamming', 'N', 21, 'nTheta', 16, ...
                           'bpRel', 1.6, 'lpCut', 0.20, 'dcGain', 0.5);
cfg.filters.gabor = struct('nTheta', 16, 'nFreq', 9, 'sigmaK', 5/12, ...
                           'freqRange', cfg.freq.range, ...
                           'sigmaMul', 0.7, 'interp', true, 'outputMode', 'match');
cfg.filters.stft  = struct('W', 32, 'stepFrac', 0.5, 'n', 3, 'bw', 0.10, 'angBW', pi/4);   % A7: filterSTFT doc cac field nay

% 4 baseline cho luoi chinh: DE XUAT, chot cung A5 o M1 (ghi ly do vao docs/baseline_choice.md)
cfg.baselines = {'mean5', 'gauss', 'median', 'wiener'};

%% 7. Hau xu ly va danh gia (A8)
cfg.post = struct('margin', 16, 'spurLen', 10);
cfg.eval.match   = struct('dist', 14, 'angle', pi/9, 'useType', false);
cfg.eval.useNFIQ2 = false;                  % bat khi da cai NFIQ2 (docs/nfiq2_setup.md)
cfg.eval.nfiq2    = struct('exe', '');

%% 8. Cac stage cua run_all (CONVENTIONS muc 5)
% M1, M2: chi chay tren tuning. FINAL: tap test, chi chay khi frozen = true.
cfg.frozen = false;     % A1 doi thanh true ngay khi gan tag 'freeze'

cfg.stage.M1.imageSet  = 'tuning';
cfg.stage.M1.noise     = cfg.noise.typesV1;
cfg.stage.M1.filters   = {'mean3', 'mean5', 'gauss', 'median', 'wiener', 'butter', 'notch'};
cfg.stage.M1.maxImages = 10;

cfg.stage.M2.imageSet  = 'tuning';
cfg.stage.M2.noise     = cfg.noise.typesGrid;
cfg.stage.M2.filters   = [cfg.baselines, {'firw', 'gabor', 'stft'}];
cfg.stage.M2.maxImages = 10;

cfg.stage.FINAL.imageSet  = 'test';
cfg.stage.FINAL.noise     = cfg.noise.typesGrid;
cfg.stage.FINAL.filters   = [cfg.baselines, {'firw', 'gabor', 'stft'}];
cfg.stage.FINAL.maxImages = 30;

cfg.filters.stft.W = 32;
cfg.filters.stft.stepFrac = 0.5;
cfg.filters.stft.n = 3;
cfg.filters.stft.bw = 0.10;
cfg.filters.stft.angBW = pi/4;
end
