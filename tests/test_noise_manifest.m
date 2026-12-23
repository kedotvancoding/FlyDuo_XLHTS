% TEST_NOISE_MANIFEST  Kiem tra seed LAN CUOI truoc khi nop: sinh lai nhieu cho tap tuning va test,
% doi chieu voi manifest da luu trong results/M2/ (tao boi runNoiseM2 luc dong bang).
%   - seed phai trung tung dong (loi neu khac: cau hinh hoac quy uoc seed da bi doi)
%   - anh nhieu (checksum) phai trung neu anh sach khong doi; neu anh sach da doi (A2 sua
%     prepImage/roiMask) thi chi canh bao, khong tinh la loi seed
% Thieu manifest hoac anh thi in SKIP. In PASS hoac bao loi. Nguoi phu trach: A3 (Minh Duc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg   = config();
types = cfg.noise.typesAll;
outDir = fullfile(cfg.paths.results, 'M2');

nCheck = 0;  nWarn = 0;
for setName = {'tuning', 'test'}
    mf = fullfile(outDir, ['noise_manifest_' setName{1} '.csv']);
    if exist(mf, 'file') ~= 2
        fprintf('test_noise_manifest: SKIP %s (chua co %s; chay runNoiseM2 luc dong bang)\n', setName{1}, mf);
        continue;
    end
    Tref = readtable(mf);
    files = unique(Tref.image, 'stable');
    if ~all(cellfun(@(f) exist(fullfile(cfg.paths.raw, f), 'file') == 2, files))
        fprintf('test_noise_manifest: SKIP %s (thieu anh trong data/raw)\n', setName{1});
        continue;
    end
    loadFn = @(name) loadOne(fullfile(cfg.paths.raw, name), cfg);
    Tnew = genNoiseSet(files', loadFn, cfg, types);

    assert(height(Tnew) == height(Tref), '%s: so dong manifest khac (%d vs %d)', ...
           setName{1}, height(Tnew), height(Tref));
    assert(isequal(Tnew.image, Tref.image) && isequal(Tnew.type, Tref.type) ...
           && isequal(Tnew.levelIdx, Tref.levelIdx), '%s: thu tu (anh, loai, muc) khac', setName{1});
    assert(isequal(Tnew.seed, Tref.seed), '%s: SEED KHAC manifest cu', setName{1});
    assert(isequal(Tnew.typeIdx, Tref.typeIdx), '%s: typeIdx khac (thu tu cfg.noise.typesAll doi?)', setName{1});

    sameClean = (Tnew.cleanChecksum == Tref.cleanChecksum);
    sameNoise = (Tnew.checksum == Tref.checksum);
    assert(all(sameNoise(sameClean)), '%s: anh nhieu khac du anh sach va seed khong doi', setName{1});
    nWarn  = nWarn + nnz(~sameClean);
    nCheck = nCheck + height(Tnew);
end

if nWarn > 0
    fprintf('(%d dong co anh sach da doi so voi manifest: prepImage/roiMask thay doi, seed van dung)\n', nWarn);
end
if nCheck == 0
    fprintf('test_noise_manifest: SKIP (khong co manifest nao de doi chieu)\n');
else
    fprintf('test_noise_manifest: PASS (%d dong doi chieu)\n', nCheck);
end

function I = loadOne(src, cfg)
% Giong loadClean cua runNoiseM2: uu tien prepImage cua A2, loi thi dung im2double.
    I = [];
    try
        f = fieldnames(cfg.prep);
        args = cell(1, 2*numel(f));
        for k = 1:numel(f), args{2*k-1} = f{k}; args{2*k} = cfg.prep.(f{k}); end
        I = prepImage(src, args{:});
    catch
        I = [];
    end
    if isempty(I)
        I = imread(src);
        if size(I, 3) == 3, I = rgb2gray(I); end
        I = im2double(I);
    end
    I = min(max(double(I), 0), 1);
end
