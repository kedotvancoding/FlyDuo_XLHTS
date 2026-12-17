function runNoiseM2(nSpec)
%RUNNOISEM2 Phan viec A3 cho M2: hinh pho, manifest seed, bang muc nhieu, dinh pho notch.
%   runNoiseM2        % hinh pho cho 2 anh tuning dau
%   runNoiseM2(nSpec) % hinh pho cho nSpec anh tuning dau
%
%   Dau ra trong results/M2/:
%     spectrum_<loai>_<anh>.png, spectrum_overview_<anh>.png   hinh pho 2D
%     noise_manifest_tuning.csv, noise_manifest_test.csv       seed + checksum moi (anh, loai, muc)
%                                                              (test chi ghi khi du 30 anh trong data/raw)
%     noise_levels_table.csv                                   MSE / PSNR tung (anh, loai, muc) tren tuning
%     notch_peaks.csv                                          dinh pho nhieu tuan hoan cho A7
%   Chay duoc tu bat ky thu muc nao. Can anh trong data/raw (khong nam trong Git).


    if nargin < 1, nSpec = 2; end
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    addpath(genpath(fullfile(root, 'src')));
    addpath(fullfile(root, 'config'));
    cfg   = config();
    types = cfg.noise.typesAll;

    outDir = fullfile(cfg.paths.results, 'M2');
    if ~exist(outDir, 'dir'), mkdir(outDir); end

    % --- 1. Hinh pho, bang muc nhieu, dinh notch: tren tap tuning ---
    files = readList(cfg.data.lists.tuning);
    assert(~isempty(files) && allPresent(files, cfg.paths.raw), ...
        'runNoiseM2:data', 'Thieu anh tuning trong %s (xem data/lists/tuning.csv).', cfg.paths.raw);

    rows = {};
    for i = 1:numel(files)
        [I, usedPrep] = loadClean(fullfile(cfg.paths.raw, files{i}), cfg);
        if i == 1 && ~usedPrep
            fprintf('(prepImage chua dung duoc: tam dung im2double, nen chay lai khi A2 xong)\n');
        end
        [~, label] = fileparts(files{i});
        if i <= nSpec
            plotNoiseSpectra(I, label, i, cfg, outDir, types);
        end
        bank = genNoisyBank(I, i, cfg, types);
        for k = 1:numel(bank)
            mse = mean((bank(k).img(:) - I(:)).^2);
            rows(end+1, :) = {files{i}, bank(k).type, bank(k).levelIdx, bank(k).level, ...
                              mse, 10*log10(1 / max(mse, eps))}; %#ok<AGROW>
        end
        if i == 1, szFirst = size(I); end
    end
    T = cell2table(rows, 'VariableNames', {'image', 'type', 'levelIdx', 'level', 'MSE', 'PSNR_dB'});
    writetable(T, fullfile(outDir, 'noise_levels_table.csv'));

    [~, peaks] = noisePeaks(cfg, szFirst);
    Tp = table((1:size(peaks, 1))', peaks(:, 1), peaks(:, 2), hypot(peaks(:, 1), peaks(:, 2)), ...
               'VariableNames', {'k', 'fx', 'fy', 'r'});
    writetable(Tp, fullfile(outDir, 'notch_peaks.csv'));

    % --- 2. Manifest seed cho tuning va test ---
    sets = {'tuning', 'test'};
    for s = 1:numel(sets)
        f = readList(cfg.data.lists.(sets{s}));
        if isempty(f) || ~allPresent(f, cfg.paths.raw)
            fprintf('Bo qua manifest "%s": thieu anh trong data/raw.\n', sets{s});
            continue;
        end
        loadFn = @(name) loadClean(fullfile(cfg.paths.raw, name), cfg);
        genNoiseSet(f, loadFn, cfg, types, ...
                    fullfile(outDir, ['noise_manifest_' sets{s} '.csv']));
    end
    fprintf('runNoiseM2: xong, xem %s\n', outDir);
end

function [I, usedPrep] = loadClean(src, cfg)
% Anh sach: uu tien prepImage cua A2 (dung tham so cfg.prep), neu loi thi im2double.
    I = [];  usedPrep = false;
    try
        f = fieldnames(cfg.prep);
        args = cell(1, 2 * numel(f));
        for k = 1:numel(f)
            args{2*k-1} = f{k};
            args{2*k}   = cfg.prep.(f{k});
        end
        img = imread(src);
        if size(img, 3) == 3, img = rgb2gray(img); end
        I = prepImage(img, args{:});
        usedPrep = ~isempty(I);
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

function ok = allPresent(files, rawDir)
    ok = all(cellfun(@(f) exist(fullfile(rawDir, f), 'file') == 2, files));
end

function files = readList(listFile)
% Doc cot ten file trong data/lists/*.csv (bo qua dong ghi chu o dau file), giong run_all.
    files = {};
    if exist(listFile, 'file') ~= 2, return; end
    txt = fileread(listFile);
    txt = strrep(txt, char(13), '');
    txt = strrep(txt, char([239 187 191]), '');
    lines = strsplit(txt, char(10));
    start = 0;
    for k = 1:numel(lines)
        parts = strsplit(lines{k}, ',');
        if any(strcmp(lower(strtrim(parts{1})), {'filename', 'file', 'name'}))
            start = k;  break;
        end
    end
    if start == 0, return; end
    for k = start+1:numel(lines)
        parts = strsplit(lines{k}, ',');
        s = strtrim(strrep(parts{1}, '"', ''));
        if ~isempty(s), files{end+1} = s; end %#ok<AGROW>
    end
end
