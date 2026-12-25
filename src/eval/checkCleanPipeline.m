% CHECKCLEANPIPELINE Kiem thu trich minutiae anh sach va kiem tra suy giam qua pipeline.
% Chu ky: report = checkCleanPipeline(cleanImages, cfg, params)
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
            cfg = config();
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
    elseif isfield(cfg, 'stage') && isfield(cfg.stage, 'M2')
        filterNames = cfg.stage.M2.filters;
    elseif isfield(cfg, 'run') && isfield(cfg.run, 'filters') && ~isempty(cfg.run.filters)
        filterNames = cfg.run.filters;
    else
        filterNames = {'mean5', 'gauss', 'median', 'wiener', 'firw', 'gabor', 'stft'};
    end

    fnPrep   = pickFunc('prepImage', @localPrepImage);
    fnMask   = pickFunc('roiMask',   @localRoiMask);
    fnOrient = pickFunc('estOrient', @localEstOrient);
    fnFreq   = pickFunc('estFreq',   @localEstFreq);

    if any(strcmp(filterNames, 'gabor')) && isFuncFile('gaborBank')
        if ~isfield(cfg, 'filters') || ~isstruct(cfg.filters), cfg.filters = struct(); end
        if ~isfield(cfg.filters, 'gabor'), cfg.filters.gabor = struct(); end
        if ~isfield(cfg.filters.gabor, 'bank'), cfg.filters.gabor.bank = gaborBank(cfg.filters.gabor); end
    end

    imgs = resolveCleanImages(cleanImages, cfg, fnPrep);
    nImg = numel(imgs);
    fprintf('=== Kiem tra anh sach qua pipeline (%d anh | %d bo loc) ===\n', nImg, numel(filterNames));

    stabRows = {};
    degRows  = {};
    pm = char(177);

    for i = 1:nImg
        clean = min(max(double(imgs(i).I), 0), 1);
        iname = imgs(i).name;

        mask = logical(callMaskSafe(fnMask, clean, cfg.mask));
        if ~isequal(size(mask), size(clean)) || ~any(mask(:))
            mask = true(size(clean));
        end

        % 1. Kiem thu bo trich minutiae tren anh sach
        [minuRef, ~] = postprocess(clean, mask, cfg.post);
        nMinu   = size(minuRef, 1);
        nEnd    = sum(minuRef(:, 4) == 1);
        nBif    = sum(minuRef(:, 4) == 2);
        roiPct  = 100 * mean(mask(:));

        [~, ~, selfF1] = matchMinutiae(minuRef, minuRef, cfg.eval.match);

        cleanPert = min(max(clean * 0.98 + 0.01, 0), 1);
        [minuPert, ~] = postprocess(cleanPert, mask, cfg.post);
        [~, ~, pertF1] = matchMinutiae(minuPert, minuRef, cfg.eval.match);

        nfiqClean = NaN;
        if cfg.eval.useNFIQ2
            nfiqClean = runNFIQ2(clean, cfg.eval.nfiq2);
        end

        stabOk = (nMinu > 0) && (abs(selfF1 - 1) < 1e-6) && (pertF1 >= params.minF1);
        stabRows(end+1, :) = {iname, roiPct, nMinu, nEnd, nBif, selfF1, pertF1, nfiqClean, stabOk}; %#ok<AGROW>

        theta = getOrientSafe(fnOrient, clean, mask, cfg);
        freq  = getFreqSafe(fnFreq, clean, mask, theta, cfg);

        % 2. Cho anh sach di qua tung bo loc (khong them nhieu)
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
                Ienh = double(fh(clean, mask, theta, freq, cfg.filters.(fname)));
                if any(strcmp(fname, {'firw', 'gabor', 'stft'})) && exist('matchStats', 'file') == 2
                    Ienh = matchStats(Ienh, mask, cfg.prep.TargetMean, cfg.prep.TargetStd);
                end
                dt = toc;
                Ienh = min(max(Ienh, 0), 1);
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
        listFile = cfg.data.lists.tuning;
        maxN = 10;
        if isfield(cfg, 'stage') && isfield(cfg.stage, 'M2')
            listFile = cfg.data.lists.(cfg.stage.M2.imageSet);
            maxN = cfg.stage.M2.maxImages;
        end
        files = readCsvFiles(listFile);
        n = min(numel(files), maxN);
        for k = 1:n
            p = findImgFile(cfg.paths.raw, files{k});
            if ~isempty(p)
                imgs(end+1).name = files{k}; %#ok<AGROW>
                imgs(end).I = callPrepSafe(fnPrep, p, cfg.prep);
            end
        end
        return;
    end
    if ischar(cleanImages) || (isstring(cleanImages) && isscalar(cleanImages))
        src = char(cleanImages);
        if exist(src, 'file') == 2 && endsWith(lower(src), '.csv')
            files = readCsvFiles(src);
            for k = 1:numel(files)
                p = findImgFile(cfg.paths.raw, files{k});
                if ~isempty(p)
                    imgs(end+1).name = files{k}; %#ok<AGROW>
                    imgs(end).I = callPrepSafe(fnPrep, p, cfg.prep);
                end
            end
        end
    elseif iscell(cleanImages)
        for k = 1:numel(cleanImages)
            item = cleanImages{k};
            if isnumeric(item)
                imgs(end+1).name = sprintf('clean_mat_%d', k); %#ok<AGROW>
                imgs(end).I = callPrepSafe(fnPrep, item, cfg.prep);
            else
                p = findImgFile(cfg.paths.raw, char(item));
                if ~isempty(p)
                    imgs(end+1).name = char(item); %#ok<AGROW>
                    imgs(end).I = callPrepSafe(fnPrep, p, cfg.prep);
                end
            end
        end
    end
end

function out = callPrepSafe(fh, src, params)
    if ischar(src) || isstring(src)
        raw = imread(char(src));
    else
        raw = src;
    end
    if size(raw, 3) == 3
        raw = rgb2gray(raw);
    end
    out = callWithStructOrNV(fh, raw, sanitizePrepParams(params));
end

function out = callMaskSafe(fh, I, params)
    out = callWithStructOrNV(fh, I, sanitizeMaskParams(params));
end

function pOut = sanitizePrepParams(params)
    pOut = struct();
    if ~isstruct(params), return; end
    if isfield(params, 'blockSize') && ~isfield(params, 'Block'), params.Block = params.blockSize; end
    if isfield(params, 'meanTarget') && ~isfield(params, 'TargetMean'), params.TargetMean = params.meanTarget; end
    if isfield(params, 'stdTarget') && ~isfield(params, 'TargetStd'), params.TargetStd = params.stdTarget; end
    validKeys = {'Block', 'Method', 'ThrRatio', 'TargetMean', 'TargetStd'};
    for k = 1:numel(validKeys)
        key = validKeys{k};
        if isfield(params, key) && ~isempty(params.(key))
            pOut.(key) = params.(key);
        end
    end
end

function pOut = sanitizeMaskParams(params)
    pOut = struct();
    if ~isstruct(params), return; end
    if isfield(params, 'blockSize') && ~isfield(params, 'Block'), params.Block = params.blockSize; end
    validKeys = {'Block', 'Method', 'ThrRatio', 'Close', 'Open'};
    for k = 1:numel(validKeys)
        key = validKeys{k};
        if isfield(params, key) && ~isempty(params.(key))
            pOut.(key) = params.(key);
        end
    end
end

function out = callWithStructOrNV(fh, firstArg, params)
    if nargin(fh) < 0
        fields = fieldnames(params);
        args = cell(1, 2 * numel(fields));
        for k = 1:numel(fields)
            args{2*k - 1} = fields{k};
            args{2*k} = params.(fields{k});
        end
        out = fh(firstArg, args{:});
    else
        out = fh(firstArg, params);
    end
end

function fnName = mapFilterFuncName(shortName)
    map = struct('mean','filterMean', 'mean3','filterMean', 'mean5','filterMean', ...
                 'gauss','filterGauss', 'median','filterMedian', 'wiener','filterWiener', ...
                 'butter','filterButter', 'notch','filterNotch', ...
                 'firw','filterFIRW', 'gabor','filterGabor', 'stft','filterSTFT');
    if isfield(map, shortName), fnName = map.(shortName); else, fnName = ['filter' shortName]; end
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
        if isempty(ln) || ln(1) == '%', continue; end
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
    [theta, ~] = fh(I, mask, cfg.orient);
    theta = mod(double(theta), pi);
    theta(~isfinite(theta) | theta >= pi) = 0;
end

function freq = getFreqSafe(fh, I, mask, theta, cfg)
    freq = callTrim(fh, I, mask, theta, cfg.freq);
    fr = cfg.freq.range;
    freq(~isfinite(freq)) = cfg.freq.default;
    freq = min(max(double(freq), fr(1)), fr(2));
end

function I = localPrepImage(src, p)
    if ischar(src) || isstring(src), I = imread(char(src)); else, I = src; end
    if size(I, 3) == 3, I = rgb2gray(I); end
    I = im2double(I);
    mk = localRoiMask(I, p);
    if any(mk(:))
        mu = mean(I(mk)); sd = max(std(I(mk), 1), 1e-6);
        I = min(max((I - mu) / sd * 0.2 + 0.5, 0), 1);
    end
end

function mask = localRoiMask(I, p)
    blk = 16; if isstruct(p) && isfield(p, 'Block'), blk = p.Block; end
    [h, w] = size(I);
    sMap = blockproc(double(I), [blk blk], @(b) std(b.data(:), 1));
    if max(sMap(:)) < 1e-9, mask = true(h, w); return; end
    thr = graythresh(mat2gray(sMap)) * (max(sMap(:)) - min(sMap(:))) + min(sMap(:));
    mb = imfill(imopen(imclose(sMap > thr, ones(3)), ones(3)), 'holes');
    cc = bwconncomp(mb, 8);
    if cc.NumObjects > 1
        [~, kMax] = max(cellfun(@numel, cc.PixelIdxList));
        mb = false(size(mb)); mb(cc.PixelIdxList{kMax}) = true;
    end
    mask = logical(imresize(mb, [h w], 'nearest'));
    if ~any(mask(:)), mask = true(h, w); end
end

function [theta, coh] = localEstOrient(I, ~, ~)
    theta = zeros(size(I)); coh = ones(size(I));
end

function freq = localEstFreq(I, ~, ~, params)
    freq = params.default * ones(size(I));
end

function files = readCsvFiles(listFile)
    files = {};
    if exist(listFile, 'file') ~= 2, return; end
    txt = strrep(fileread(listFile), char(13), '');
    lines = strsplit(txt, char(10));
    start = 0;
    for k = 1:numel(lines)
        parts = strsplit(lines{k}, ',');
        first = lower(strtrim(parts{1}));
        if any(strcmp(first, {'filename', 'file', 'name'}))
            start = k; break;
        end
    end
    if start == 0, return; end
    for k = start+1:numel(lines)
        parts = strsplit(lines{k}, ',');
        s = strtrim(strrep(parts{1}, '"', ''));
        if ~isempty(s), files{end+1} = s; end %#ok<AGROW>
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
    cfg.prep = struct('Block', 16, 'TargetMean', 0.5, 'TargetStd', 0.2);
    cfg.mask = struct('Block', 16);
    cfg.orient = struct('blockSize', 16, 'smoothSigma', 8);
    cfg.freq = struct('default', 1/9, 'range', [1/15, 1/5]);
    cfg.post = struct('margin', 16, 'spurLen', 10);
    cfg.eval.match = struct('dist', 14, 'angle', pi/9, 'useType', false);
    cfg.eval.useNFIQ2 = false;
    cfg.eval.nfiq2 = struct('exe', '');
end