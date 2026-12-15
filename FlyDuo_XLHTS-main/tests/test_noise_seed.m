% TEST_NOISE_SEED  Kiem tra seed co dinh: chay lai ra dung anh nhieu, seed trung run_all.
% Khong can du lieu that (dung anh tong hop). In PASS hoac bao loi.
% Nguoi phu trach: A3 (Minh Duc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg   = config();
types = cfg.noise.typesAll;

[X, Y] = meshgrid(1:128);
syn   = 0.5 + 0.3 * sin(2*pi*(X*cos(pi/6) + Y*sin(pi/6)) / 9);
imgs  = {syn, fliplr(syn)};                    % 2 anh gia, imgIdx = 1, 2
names = {'A', 'B'};
loadFn = @(nm) imgs{strcmp(names, nm)};

%% 1. Chay 2 lan: manifest (seed + checksum) giong het
T1 = genNoiseSet(names, loadFn, cfg, types);
T2 = genNoiseSet(names, loadFn, cfg, types);
assert(isequal(T1.checksum, T2.checksum) && isequal(T1.seed, T2.seed), ...
       'Chay lai khong ra cung anh nhieu');
assert(height(T1) == numel(names) * numel(types) * cfg.noise.nLevels, 'Sai so dong manifest');

%% 2. Seed trung dung quy uoc CONVENTIONS muc 4: cfg.seedFor(imgIdx, typeIdx, levelIdx)
assert(numel(unique(T1.seed)) == height(T1), 'Seed bi trung');
for r = 1:height(T1)
    tIdx = find(strcmp(cfg.noise.typesAll, T1.type{r}));
    assert(T1.typeIdx(r) == tIdx, 'typeIdx sai (phai theo cfg.noise.typesAll)');
    assert(T1.seed(r) == cfg.seedFor(T1.imgIdx(r), tIdx, T1.levelIdx(r)), 'Seed khac cfg.seedFor');
end

%% 3. Anh trong bank = anh ma run_all dua vao bo loc (cung addNoise, cung seed, cung opts)
for i = 1:numel(imgs)
    bank = genNoisyBank(imgs{i}, i, cfg, types);
    for k = 1:numel(bank)
        ty = bank(k).type;  lv = bank(k).levelIdx;
        op = struct();
        if strcmp(ty, 'blur'), op.contrast = cfg.noise.blur.contrast(lv); end
        for e = {'fIn', 'fOut', 'angle', 'fc'}                 % giong noiseOpts() cua run_all
            if isfield(cfg.noise.(ty), e{1}), op.(e{1}) = cfg.noise.(ty).(e{1}); end
        end
        ref = addNoise(imgs{i}, ty, cfg.noise.(ty).levels(lv), cfg.seedFor(i, bank(k).typeIdx, lv), op);
        assert(isequal(bank(k).img, ref), 'bank khac anh run_all: %s muc %d', ty, lv);
    end
end

%% 4. Doi seed goc thi anh nhieu phai khac (tru blur: tat dinh)
cfg2 = cfg;
cfg2.seedFor = @(imgIdx, typeIdx, level) cfg.noise.baseSeed + 1 + 10000*imgIdx + 100*typeIdx + level;
T3 = genNoiseSet(names, loadFn, cfg2, types);
isRand = ~strcmp(T1.type, 'blur');
assert(all(T1.checksum(isRand) ~= T3.checksum(isRand)), 'Doi seed goc ma anh van giong');
assert(all(T1.checksum(~isRand) == T3.checksum(~isRand)), 'blur phai khong phu thuoc seed');

%% 5. Thu tu goi khong anh huong ket qua
b1 = genNoisyBank(syn, 1, cfg, types);
b2 = genNoisyBank(syn, 1, cfg, fliplr(types));
for k = 1:numel(b1)
    j = find(strcmp({b2.type}, b1(k).type) & [b2.levelIdx] == b1(k).levelIdx);
    assert(isequal(b1(k).img, b2(j).img), 'Ket qua phu thuoc thu tu loai nhieu: %s', b1(k).type);
end

%% 6. Fallback khi khong co cfg.seedFor (ten anh): van tai lap
c0 = struct('noise', struct('baseSeed', 5));
a = genNoisyBank(syn, 'x.tif', c0, {'awgn'});
b = genNoisyBank(syn, 'x.tif', c0, {'awgn'});
assert(isequal(a(1).img, b(1).img) && a(1).seed == noiseSeed('x.tif', 'awgn', a(1).level, 5), ...
       'Fallback noiseSeed khong tai lap');

fprintf('test_noise_seed: PASS\n');
