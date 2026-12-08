% TEST_NOISE_A2  Kiem thu bo sinh nhieu (typesAll x nLevels muc) tren ANH THAT cua A2 (tap tuning).
% Can anh trong data/raw (khong nam trong Git); thieu anh thi in SKIP. In PASS hoac bao loi.
% Nguoi phu trach: A3 (Minh Duc)
root = fileparts(faileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg   = config();
types = cfg.noise.typesAll;

% Doc danh sach tuning (bo qua dong ghi chu o dau file)
txt = strrep(fileread(cfg.data.lists.tuning), char(13), '');
txt = strrep(txt, char([239 187 191]), '');
lines = strsplit(txt, char(10));
start = find(cellfun(@(l) any(strcmpi(strtrim(strtok(l, ',')), {'filename','file','name'})), lines), 1);
files = {};
for k = start+1:numel(lines)
    s = strtrim(strrep(strtok(lines{k}, ','), '"', ''));
    if ~isempty(s), files{end+1} = s; end %#ok<SAGROW>
end
have = cellfun(@(f) exist(fullfile(cfg.paths.raw, f), 'file') == 2, files);
if isempty(files) || ~all(have)
    fprintf('test_noise_A2: SKIP (thieu anh tuning trong %s)\n', cfg.paths.raw);
    return;
end

nL = cfg.noise.nLevels;
for i = 1:numel(files)
    I = imread(fullfile(cfg.paths.raw, files{i}));
    if size(I, 3) == 3, I = rgb2gray(I); end
    I = min(max(im2double(I), 0), 1);
    bank = genNoisyBank(I, i, cfg, types);

    % 1. Du so anh, dung dinh dang, nam trong [0,1]
    assert(numel(bank) == nL * numel(types), 'Sai so anh nhieu');
    for k = 1:numel(bank)
        assert(isequal(size(bank(k).img), size(I)), 'Sai kich thuoc: %s', files{i});
        assert(all(bank(k).img(:) >= 0 & bank(k).img(:) <= 1), 'Ngoai [0,1]');
    end

    % 2. Tai lap
    bank2 = genNoisyBank(I, i, cfg, types);
    for k = 1:numel(bank)
        assert(isequal(bank(k).img, bank2(k).img), 'Khong tai lap duoc: %s', files{i});
    end

    % 3. Moi (loai, muc) co seed rieng
    assert(numel(unique([bank.seed])) == numel(bank), 'Seed bi trung');

    % 4. Muc nhieu tang thi sai so (MSE) tang
    for t = 1:numel(types)
        sel = bank(strcmp({bank.type}, types{t}));
        m = arrayfun(@(b) mean((b.img(:) - I(:)).^2), sel);
        assert(issorted(m, 'strictascend'), 'MSE khong tang theo muc: %s / %s', files{i}, types{t});
    end

    % 5. Salt & pepper: ti le pixel bi doi ~ d (tru pixel da la 0/1 san)
    sp = bank(strcmp({bank.type}, 'saltpepper'));
    for k = 1:numel(sp)
        hit = (sp(k).img ~= I);
        assert(abs(mean(hit(:)) - sp(k).level) < 0.03, 'Mat do S&P sai');
    end
end

fprintf('test_noise_A2: PASS (%d anh tuning x %d loai x %d muc)\n', numel(files), numel(types), nL);
