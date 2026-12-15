% RUNNFIQ2BATCH Cham diem NFIQ2 hang loat cho nhieu anh van tay va xuat file CSV.
% Chu ky: T = runNFIQ2Batch(source, params, outCsv)
% Dau vao:
%   source : 1 trong 3 dang:
%              - duong dan file CSV danh sach anh (co cot 'file' hoac 'name')
%              - duong dan thu muc chua anh (tu quet ca thu muc con)
%              - cell array / string array cac ten file hoac duong dan anh
%   params : struct cau hinh cfg.eval.nfiq2 (params.exe, tuy chon params.rawDir)
%   outCsv : (tuy chon) duong dan file CSV luu ket qua, bo trong neu khong xuat
% Dau ra:
%   T      : table gom cac cot {'file', 'path', 'nfiq2', 'status'}
% Nguoi phu trach: A8 - Le Duc

function T = runNFIQ2Batch(source, params, outCsv)
    if nargin < 2 || isempty(params)
        params = struct();
    end
    if nargin < 3
        outCsv = '';
    end

    rootDir = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    if isfield(params, 'rawDir') && ~isempty(params.rawDir)
        rawDir = char(params.rawDir);
    else
        rawDir = fullfile(rootDir, 'data', 'raw');
    end

    % 1. Gom danh sach duong dan anh tu source
    [names, paths] = resolveImageSources(source, rawDir);
    n = numel(names);

    scores = nan(n, 1);
    status = repmat({'ok'}, n, 1);

    fprintf('=== Chay NFIQ2 hang loat: %d anh ===\n', n);
    for k = 1:n
        if isempty(paths{k}) || exist(paths{k}, 'file') ~= 2
            status{k} = 'missing';
            fprintf('[%d/%d] %-24s -> THIEU FILE\n', k, n, names{k});
            continue;
        end

        s = runNFIQ2(paths{k}, params);
        scores(k) = s;
        if isnan(s)
            status{k} = 'failed';
            fprintf('[%d/%d] %-24s -> NaN (loi NFIQ2)\n', k, n, names{k});
        else
            fprintf('[%d/%d] %-24s -> %.0f\n', k, n, names{k}, s);
        end
    end

    T = table(names, paths, scores, status, ...
        'VariableNames', {'file', 'path', 'nfiq2', 'status'});

    % Thong ke nhanh ra Command Window
    valid = scores(~isnan(scores));
    if ~isempty(valid)
        fprintf('Tong ket: %d/%d hop le | mean = %.2f +- %.2f | min = %.0f | max = %.0f\n', ...
            numel(valid), n, mean(valid), std(valid), min(valid), max(valid));
    else
        fprintf('Tong ket: 0/%d anh cham duoc diem NFIQ2.\n', n);
    end

    % 2. Xuat ra file CSV neu co outCsv
    if ~isempty(outCsv)
        outCsv = char(outCsv);
        outFolder = fileparts(outCsv);
        if ~isempty(outFolder) && ~exist(outFolder, 'dir')
            mkdir(outFolder);
        end
        writeBatchCsv(outCsv, T);
        fprintf('Da luu bang diem NFIQ2 tai: %s\n', outCsv);
    end
end

%% ===================== Ham phu noi bo =====================
function [names, paths] = resolveImageSources(source, rawDir)
    names = {};
    paths = {};

    if isstring(source)
        if isscalar(source)
            source = char(source);
        else
            source = cellstr(source);
        end
    end

    if ischar(source)
        if exist(source, 'dir') == 7
            [names, paths] = scanFolderImages(source);
        elseif exist(source, 'file') == 2 && endsWith(lower(source), '.csv')
            fileList = readCsvFileList(source);
            [names, paths] = mapNamesToPaths(fileList, rawDir);
        elseif exist(source, 'file') == 2
            [~, fn, ext] = fileparts(source);
            names = {[fn, ext]};
            paths = {source};
        else
            error('runNFIQ2Batch:NotFound', 'Khong tim thay nguon du lieu: %s', source);
        end
    elseif iscell(source)
        [names, paths] = mapNamesToPaths(source, rawDir);
    else
        error('runNFIQ2Batch:InvalidInput', 'source phai la duong dan CSV, thu muc, hoac cell array.');
    end
end

function [names, paths] = mapNamesToPaths(items, rawDir)
    n = numel(items);
    names = cell(n, 1);
    paths = cell(n, 1);
    for k = 1:n
        item = strtrim(char(items{k}));
        if exist(item, 'file') == 2
            [~, fn, ext] = fileparts(item);
            names{k} = [fn, ext];
            paths{k} = item;
        else
            names{k} = item;
            paths{k} = findImageInTree(rawDir, item);
        end
    end
end

function [names, paths] = scanFolderImages(folderDir)
    exts = {'.tif', '.tiff', '.bmp', '.png', '.jpg', '.jpeg', '.pgm'};
    names = {};
    paths = {};
    dirs = strsplit(genpath(folderDir), pathsep);
    for d = 1:numel(dirs)
        if isempty(dirs{d}), continue; end
        listing = dir(dirs{d});
        for k = 1:numel(listing)
            if listing(k).isdir, continue; end
            [~, ~, ext] = fileparts(listing(k).name);
            if any(strcmpi(ext, exts))
                names{end+1, 1} = listing(k).name; %#ok<AGROW>
                paths{end+1, 1} = fullfile(dirs{d}, listing(k).name); %#ok<AGROW>
            end
        end
    end
end

function files = readCsvFileList(listFile)
    files = {};
    txt = fileread(listFile);
    txt = strrep(txt, char(13), '');
    lines = strsplit(txt, char(10));
    lines = lines(~cellfun(@(s) isempty(strtrim(s)), lines));
    if numel(lines) < 2, return; end

    hdr = lower(strtrim(strsplit(lines{1}, ',', 'CollapseDelimiters', false)));
    col = [];
    for c = 1:numel(hdr)
        if contains(hdr{c}, 'file') || contains(hdr{c}, 'name')
            col = c;
            break;
        end
    end
    if isempty(col)
        error('runNFIQ2Batch:BadCsv', '%s phai co cot "file" hoac "name".', listFile);
    end

    for k = 2:numel(lines)
        parts = strsplit(lines{k}, ',', 'CollapseDelimiters', false);
        if numel(parts) >= col
            s = strtrim(strrep(parts{col}, '"', ''));
            if ~isempty(s)
                files{end+1, 1} = s; %#ok<AGROW>
            end
        end
    end
end

function p = findImageInTree(rawDir, name)
    p = '';
    if ~exist(rawDir, 'dir'), return; end
    dirs = strsplit(genpath(rawDir), pathsep);
    for k = 1:numel(dirs)
        if isempty(dirs{k}), continue; end
        q = fullfile(dirs{k}, name);
        if exist(q, 'file') == 2
            p = q;
            return;
        end
    end
end

function writeBatchCsv(fn, T)
    fid = fopen(fn, 'w');
    cl = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fprintf(fid, 'file,nfiq2,status\n');
    for k = 1:height(T)
        fprintf(fid, '%s,%.6g,%s\n', T.file{k}, T.nfiq2(k), T.status{k});
    end
end
