% CHECKCLEANPIPELINE Kiem thu trich minutiae anh sach va kiem tra suy giam qua pipeline.
% Chu ky: report = checkCleanPipeline(cleanImages, cfg, params)
% Dau vao:
%   cleanImages : (tuy chon) 1 trong cac dang:
%                   - [] : tu doc danh sach theo cfg.run.imageSet (hoac tao anh gia neu chua co)
%                   - duong dan file CSV (tuning.csv / test.csv) hoac thu muc anh
%                   - cell array cac duong dan anh hoac ma tran anh [0,1]
%   cfg         : (tuy chon) struct tu config(stage), mac dinh config('M2')
%   params      : (tuy chon) struct nguong kiem tra suy giam:
%                   .filters      - cell array ten bo loc can kiem tra
%                   .minPSNR      - nguong PSNR toi thieu tren anh sach (dB, mac dinh 25)
%                   .minSSIM      - nguong SSIM toi thieu tren anh sach (mac dinh 0.85)
%                   .minF1        - nguong giu minutiae F1 toi thieu (mac dinh 0.80)
%                   .maxNFIQ2Drop - do giam NFIQ2 toi da cho phep (mac dinh 5)
%                   .outDir       - thu muc xuat bao cao CSV (bo trong neu khong xuat)
% Dau ra:
%   report      : struct gom:
%                   .stability   - table kiem tra do on dinh minutiae tren anh sach
%                   .degradation - table ket qua tung (anh sach x bo loc)
%                   .summary     - table tong hop mean +- std theo bo loc tren anh sach
%                   .allPassed   - true neu tat ca bo loc that dat nguong khong suy giam
% Nguoi phu trach: A8 - Le Duc

function report = checkCleanPipeline(cleanImages, cfg, params)
    rootDir = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    addpath(genpath(fullfile(rootDir, 'src')));
    if exist(fullfile(rootDir, 'config'), 'dir')
        addpath(fullfile(rootDir, 'config'));
    end

    if nargin < 1, cleanImages = []; end
    if nargin < 2 || isempty(cfg)
        if exist('config', 'file') == 2
            cfg = config('M2');
        else
            cfg = defaultFallbackConfig(rootDir);
        end
    end
    if nargin < 3 || isempty(params)
        params = struct();
    end

    if ~isfield(params, 'minPSNR')      || isempty(params.minPSNR),      params.minPSNR      = 25.0; end
    if ~isfield(params, 'minSSIM')      || isempty(params.minSSIM),      params.minSSIM      = 0.85; end
    if ~isfield(params, 'minF1')        || isempty(params.minF1),        params.minF1        = 0.80; end
    if ~isfield(params, 'maxNFIQ2Drop') || isempty(params.maxNFIQ2Drop), params.maxNFIQ2Drop = 5.0;  end
    if ~isfield(params, 'outDir'),       params.outDir = ''; end
    if isfield(params, 'filters') && ~isempty(params.filters)
        filterNames = params.filters;
    else
        filterNames = cfg.run.filters;
    end

    % Lay ham that neu co trong src/, neu chua co thi dung fallback noi bo
    fnPrep   = pickFunc('prepImage', @localPrepImage);
    fnMask   = pickFunc('roiMask',   @localRoiMask);
    fnOrient = pickFunc('estOrient', @localEstOrient);
    fnFreq   = pickFunc('estFreq',   @localEstFreq);

    if any(strcmp(filterNames, 'gabor')) && isFuncFile('gaborBank') && ~isfield(cfg.filters.gabor, 'bank')
        cfg.filters.gabor.bank = gaborBank(cfg.filters.gabor);
    end

    % 1. Tai danh sach anh sach
    imgs = resolveCleanImages(cleanImages, cfg, fnPrep);
    nImg = numel(imgs);
    fprintf('=== Kiem tra anh sach qua pipeline (%d anh | %d bo loc) ===\n', nImg, numel(filterNames));

    stabRows = {};
    degRows  = {};
    pm = char(177);

    for i = 1:nImg
        clean = imgs(i).I;
        iname = imgs(i).name;

        mask = logical(callTrim(fnMask, clean, cfg.mask));
        if ~isequal(size(mask), size(clean)) || ~any(mask(:))
            mask = true(size(clean));
        end

        % 2. Kiem thu bo trich minutiae tren anh sach (dap an thay the)
        [minuRef, ~] = postprocess(clean, mask, cfg.post);
        nMinu   = size(minuRef, 1);
        nEnd    = sum(minuRef(:, 4) == 1);
        nBif    = sum(minuRef(:, 4) == 2);
        roiPct  = 100 * mean(mask(:));

        % Tu khop 1-1 voi chinh no (phai dat F1 = 1 neu nMinu > 0)
        [~, ~, selfF1] = matchMinutiae(minuRef, minuRef, cfg.eval.match);

        % Kiem tra tinh on dinh khi bien doi cuong do nhe (+-2% do sang)
        cleanPert = min(max(clean * 0.98 + 0.01, 0), 1);
        [minuPert, ~] = postprocess(cleanPert, mask, cfg.post);
        [~, ~, pertF1] = matchMinutiae(minuPert, minuRef, cfg.eval.match);

        nfiqClean = NaN;
        if cfg.eval.useNFIQ2
            nfiqClean = runNFIQ2(clean, cfg.eval.nfiq2);
        end

        stabOk = (nMinu > 0) && (abs(selfF1 - 1) < 1e-6) && (pertF1 >= params.minF1);
        stabRows(end+1, :) = {iname, roiPct, nMinu, nEnd, nBif, selfF1, pertF1, nfiqClean, stabOk}; %#ok<AGROW>

        % Uoc luong huong & tan so tren anh sach
        theta = getOrientSafe(fnOrient, clean, mask, cfg);
        freq  = getFreqSafe(fnFreq, clean, mask, theta, cfg);

        % 3. Cho anh sach di qua tung bo loc (khong them nhieu)
        for f = 1:numel(filterNames)
            fname = filterNames{f};
            fFuncName = mapFilterFuncName(fname);
            isStubFilter = ~isFuncFile(fFuncName);

            if isStubFilter
                Ienh = clean;
                dt = 0;
                label = [fname '_STUB'];
            else
                fh = str2func(fFuncName);
                tic;
                Ienh = fh(clean, mask, theta, freq, cfg.filters.(fname));
                dt = toc;
                Ienh = min(max(double(Ienh), 0), 1);
                label = fname;
            end

            q = evalQuality(Ienh, clean, mask);
            [minuEnh, ~] = postprocess(Ienh, mask, cfg.post);
            [P, R, F1] = matchMinutiae(minuEnh, minuRef, cfg.eval.match);

            nfiqEnh = NaN;
            nfiqDiff = NaN;
            if cfg.eval.useNFIQ2
                nfiqEnh = runNFIQ2(Ienh, cfg.eval.nfiq2);
                nfiqDiff = nfiqEnh - nfiqClean;
            end

            passQuality = (q.psnr >= params.minPSNR) && (q.ssim >= params.minSSIM) && (F1 >= params.minF1);
            if isfinite(nfiqDiff)
                passQuality = passQuality && (nfiqDiff >= -params.maxNFIQ2Drop);
            end

            if isStubFilter
                status = 'STUB';
            elseif passQuality
                status = 'PASS';
            else
                status = 'DEGRADED';
            end

            degRows(end+1, :) = {iname, label, q.psnr, q.ssim, P, R, F1, ...
                nfiqClean, nfiqEnh, nfiqDiff, dt, status}; %#ok<AGROW>
        end
    end

    stabVars = {'image', 'roiPct', 'nMinu', 'nEndings', 'nBifurcations', ...
                'selfF1', 'perturbF1', 'nfiq2Clean', 'stable'};
    degVars  = {'image', 'filter', 'psnr', 'ssim', 'P', 'R', 'F1', ...
                'nfiq2Clean', 'nfiq2Enh', 'nfiq2Diff', 'time', 'status'};

    stabilityTbl   = cell2table(stabRows, 'VariableNames', stabVars);
    degradationTbl = cell2table(degRows,  'VariableNames', degVars);

    % 4. Bang tong hop mean +- std theo tung bo loc tren anh sach
    uFilters = unique(degradationTbl.filter, 'stable');
    sumRows = {};
    allPassed = true;

    for f = 1:numel(uFilters)
        fl = uFilters{f};
        idx = strcmp(degradationTbl.filter, fl);
        vPsnr = degradationTbl.psnr(idx);
        vSsim = degradationTbl.ssim(idx);
        vF1   = degradationTbl.F1(idx);
        vNfiq = degradationTbl.nfiq2Diff(idx);
        stList = degradationTbl.status(idx);

        nPass = sum(strcmp(stList, 'PASS'));
        nStub = sum(strcmp(stList, 'STUB'));
        nTot  = numel(stList);

        if nStub == nTot
            overallStatus = 'STUB';
        elseif nPass == nTot
            overallStatus = 'PASS';
        else
            overallStatus = 'WARN_DEGRADED';
            allPassed = false;
        end

        psnrStr = sprintf('%.2f %s %.2f', mean(vPsnr), pm, std(vPsnr));
        ssimStr = sprintf('%.4f %s %.4f', mean(vSsim), pm, std(vSsim));
        f1Str   = sprintf('%.4f %s %.4f', mean(vF1),   pm, std(vF1));
        vNfiqOk = vNfiq(isfinite(vNfiq));
        if isempty(vNfiqOk)
            nfiqStr = 'NaN';
        else
            nfiqStr = sprintf('%+.2f %s %.2f', mean(vNfiqOk), pm, std(vNfiqOk));
        end

        sumRows(end+1, :) = {fl, nTot, nPass, psnrStr, ssimStr, f1Str, nfiqStr, overallStatus}; %#ok<AGROW>
    end

    sumVars = {'filter', 'nImages', 'nPass', 'psnr_str', 'ssim_str', 'F1_str', 'nfiq2Diff_str', 'status'};
    summaryTbl = cell2table(sumRows, 'VariableNames', sumVars);

    report = struct('stability', stabilityTbl, 'degradation', degradationTbl, ...
                    'summary', summaryTbl, 'allPassed', allPassed);

    if ~isempty(params.outDir)
        outDir = char(params.outDir);
        if ~exist(outDir, 'dir'), mkdir(outDir); end
        writetable(stabilityTbl,   fullfile(outDir, 'clean_stability.csv'));
        writetable(degradationTbl, fullfile(outDir, 'clean_degradation.csv'));
        writetable(summaryTbl,     fullfile(outDir, 'clean_summary.csv'));
        fprintf('Da luu bao cao kiem tra anh sach tai: %s\n', outDir);
    end
end

%% ===================== Cac ham phu noi bo =====================
function imgs = resolveCleanImages(cleanImages, cfg, fnPrep)
    imgs = struct('name', {}, 'I', {});

    if isempty(cleanImages)
        listFile = cfg.data.lists.(cfg.run.imageSet);
        files = readCsvFiles(listFile);
        n = min(numel(files), cfg.run.maxImages);
        for k = 1:n
            p = findImgFile(cfg.paths.raw, files{k});
            if ~isempty(p)
                imgs(end+1).name = files{k}; %#ok<AGROW>
                imgs(end).I = callTrim(fnPrep, p, cfg.prep);
            end
        end
        if isempty(imgs)
            fprintf('Chua co anh that trong data/raw -> dung 3 anh van sach gia lap de kiem tra.\n');
            for k = 1:3
                imgs(end+1).name = sprintf('synthetic_clean_%d', k); %#ok<AGROW>
                imgs(end).I = makeCleanSynthetic(k);
            end
        end
        return;
    end

    if ischar(cleanImages) || (isstring(cleanImages) && isscalar(cleanImages))
        src = char(cleanImages);
        if exist(src, 'dir') == 7
            exts = {'.tif', '.tiff', '.bmp', '.png', '.jpg', '.jpeg'};
            listing = dir(src);
            for k = 1:numel(listing)
                if listing(k).isdir, continue; end
                [~, ~, ext] = fileparts(listing(k).name);
                if any(strcmpi(ext, exts))
                    p = fullfile(src, listing(k).name);
                    imgs(end+1).name = listing(k).name; %#ok<AGROW>
                    imgs(end).I = callTrim(fnPrep, p, cfg.prep);
                end
            end
        elseif exist(src, 'file') == 2 && endsWith(lower(src), '.csv')
            files = readCsvFiles(src);
            for k = 1:numel(files)
                p = findImgFile(cfg.paths.raw, files{k});
                if ~isempty(p)
                    imgs(end+1).name = files{k}; %#ok<AGROW>
                    imgs(end).I = callTrim(fnPrep, p, cfg.prep);
                end
            end
        elseif exist(src, 'file') == 2
            [~, fn, ext] = fileparts(src);
            imgs(1).name = [fn, ext];
            imgs(1).I = callTrim(fnPrep, src, cfg.prep);
        end
    elseif iscell(cleanImages)
        for k = 1:numel(cleanImages)
            item = cleanImages{k};
            if isnumeric(item)
                imgs(end+1).name = sprintf('clean_mat_%d', k); %#ok<AGROW>
                imgs(end).I = callTrim(fnPrep, item, cfg.prep);
            else
                p = char(item);
                if exist(p, 'file') ~= 2
                    p = findImgFile(cfg.paths.raw, char(item));
                end
                if ~isempty(p) && exist(p, 'file') == 2
                    [~, fn, ext] = fileparts(p);
                    imgs(end+1).name = [fn, ext]; %#ok<AGROW>
                    imgs(end).I = callTrim(fnPrep, p, cfg.prep);
                end
            end
        end
    elseif isnumeric(cleanImages) && ndims(cleanImages) == 2
        imgs(1).name = 'clean_matrix_1';
        imgs(1).I = callTrim(fnPrep, cleanImages, cfg.prep);
    end
end

function fnName = mapFilterFuncName(shortName)
    map = struct('mean','filterMean', 'gauss','filterGauss', 'median','filterMedian', ...
                 'wiener','filterWiener', 'butter','filterButter', 'notch','filterNotch', ...
                 'firw','filterFIRW', 'gabor','filterGabor', 'stft','filterSTFT');
    if isfield(map, shortName)
        fnName = map.(shortName);
    else
        fnName = ['filter' upper(shortName(1)) shortName(2:end)];
    end
end

function fh = pickFunc(name, fallback)
    if isFuncFile(name), fh = str2func(name); else, fh = fallback; end
end

function tf = isFuncFile(name)
    tf = false;
    p = which(name);
    if isempty(p) || exist(p, 'file') ~= 2, return; end
    fid = fopen(p, 'r');
    if fid < 0, return; end
    cl = onCleanup(@() fclose(fid)); %#ok<NASGU>
    while true
        ln = fgetl(fid);
        if ~ischar(ln), return; end
        ln = strtrim(strrep(ln, char([239 187 191]), ''));
        if isempty(ln) || ln(1) == '%' || ln(1) == '#', continue; end
        tf = strncmp(ln, 'function', 8);
        return;
    end
end

function out = callTrim(fh, varargin)
    args = varargin;
    try
        n = nargin(fh);
        if n >= 0 && numel(args) > n, args = args(1:n); end
    catch
    end
    out = fh(args{:});
end

function theta = getOrientSafe(fh, I, mask, cfg)
    op = cfg.orient;
    n = -1;
    try n = nargin(fh); catch, end
    if n == 4
        theta = fh(I, mask, op.blockSize, op.smoothFactor);
    else
        theta = fh(I, mask, op);
    end
    if isFuncFile('estOrient') && isfield(op, 'outputIsRidgeDir') && op.outputIsRidgeDir
        theta = theta - pi/2;
    end
    theta = mod(theta, pi);
    theta(~isfinite(theta) | theta >= pi) = 0;
end

function freq = getFreqSafe(fh, I, mask, theta, cfg)
    freq = callTrim(fh, I, mask, theta, cfg.freq);
    fr = cfg.freq.range;
    freq(~isfinite(freq)) = cfg.freq.default;
    freq = min(max(freq, fr(1)), fr(2));
end

function I = localPrepImage(src, ~)
    if ischar(src) || isstring(src), I = imread(char(src)); else, I = src; end
    if size(I, 3) == 3, I = rgb2gray(I); end
    I = im2double(I);
end

function mask = localRoiMask(I, ~)
    mask = true(size(I));
end

function [theta, coh] = localEstOrient(I, ~, ~)
    theta = zeros(size(I));
    coh = ones(size(I));
end

function freq = localEstFreq(I, ~, ~, params)
    freq = params.default * ones(size(I));
end

function I = makeCleanSynthetic(k)
    [X, Y] = meshgrid(1:200, 1:200);
    r = sqrt((X - 100).^2 + ((Y - 115 - 4*k)/1.35).^2);
    I = 0.5 + 0.45 * cos(2*pi*r/9 + 0.6*sin(X/35 + k));
    I(92:100, 88:106) = 0.92; % tao dau van co dinh de kiem tra trich minutiae
    I = min(max(I, 0), 1);
end

function files = readCsvFiles(listFile)
    files = {};
    if exist(listFile, 'file') ~= 2, return; end
    txt = fileread(listFile);
    txt = strrep(txt, char(13), '');
    lines = strsplit(txt, char(10));
    lines = lines(~cellfun(@(s) isempty(strtrim(s)), lines));
    if numel(lines) < 2, return; end
    hdr = lower(strtrim(strsplit(lines{1}, ',', 'CollapseDelimiters', false)));
    col = [];
    for c = 1:numel(hdr)
        if contains(hdr{c}, 'file') || contains(hdr{c}, 'name')
            col = c; break;
        end
    end
    if isempty(col), return; end
    for k = 2:numel(lines)
        parts = strsplit(lines{k}, ',', 'CollapseDelimiters', false);
        if numel(parts) >= col
            s = strtrim(strrep(parts{col}, '"', ''));
            if ~isempty(s), files{end+1} = s; end %#ok<AGROW>
        end
    end
end

function p = findImgFile(rawDir, name)
    p = '';
    if ~exist(rawDir, 'dir'), return; end
    dirs = strsplit(genpath(rawDir), pathsep);
    for k = 1:numel(dirs)
        if isempty(dirs{k}), continue; end
        q = fullfile(dirs{k}, name);
        if exist(q, 'file') == 2, p = q; return; end
    end
end

function cfg = defaultFallbackConfig(rootDir)
    cfg.paths.raw = fullfile(rootDir, 'data', 'raw');
    cfg.data.lists.tuning = fullfile(rootDir, 'data', 'lists', 'tuning.csv');
    cfg.prep = struct('normalize', true, 'meanTarget', 0.5, 'stdTarget', 0.2);
    cfg.mask = struct('blockSize', 16, 'stdThresh', 0.065);
    cfg.orient = struct('blockSize', 16, 'smoothFactor', 1.5, 'outputIsRidgeDir', true);
    cfg.freq = struct('default', 1/9, 'range', [1/15, 1/5]);
    cfg.filters = struct('mean', struct('kernelSize', 5), 'gauss', struct('kernelSize', 5, 'sigma', 1.0));
    cfg.post = struct('margin', 16, 'spurLen', 10);
    cfg.eval.match = struct('dist', 14, 'angle', pi/9, 'useType', false);
    cfg.eval.useNFIQ2 = false;
    cfg.eval.nfiq2 = struct('exe', '');
    cfg.run.imageSet = 'tuning';
    cfg.run.maxImages = 10;
    cfg.run.filters = {'mean', 'gauss'};
end
