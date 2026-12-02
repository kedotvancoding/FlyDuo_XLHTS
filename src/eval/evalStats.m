% EVALSTATS Tinh thong ke mean +- std va kiem dinh cap (Wilcoxon, paired t-test).
% Chu ky: stats = evalStats(rawInput, params)
% Dau vao:
%   rawInput : 1 trong 4 dang:
%                - struct ket qua tra ve tu run_all() (co truong .rec)
%                - struct array rec
%                - table ket qua tho
%                - duong dan file raw_results.csv
%   params   : (tuy chon) struct cau hinh:
%                .alpha     - muc y nghia thong ke (mac dinh 0.05)
%                .metrics   - cell array cac chi so danh gia
%                .pairs     - cell array Nx2 cac cap {'filterA', 'filterB'} can so sanh
%                .byNoise   - true/false: kiem dinh them theo tung loai nhieu (mac dinh true)
%                .outDir    - thu muc xuat file CSV (bo trong neu khong xuat)
% Dau ra:
%   stats    : struct gom:
%                .summary   - table mean, std, median theo (filter, noise, level)
%                .overall   - table tong hop theo filter (gop cac muc/loai nhieu)
%                .paired    - table p-value kiem dinh cap Wilcoxon va paired t-test
% Nguoi phu trach: A8 - Le Duc

function stats = evalStats(rawInput, params)
    if nargin < 2 || isempty(params)
        params = struct();
    end
    if ~isfield(params, 'alpha')   || isempty(params.alpha),   params.alpha   = 0.05; end
    if ~isfield(params, 'byNoise') || isempty(params.byNoise), params.byNoise = true; end
    if ~isfield(params, 'outDir'),  params.outDir  = ''; end
    if ~isfield(params, 'metrics') || isempty(params.metrics)
        params.metrics = {'psnr', 'ssim', 'P', 'R', 'F1', 'F1type', 'nfiq2', 'time'};
    end

    % 1. Chuan hoa du lieu dau vao ve dang table
    T = normalizeRawTable(rawInput, params.metrics);
    metrics = params.metrics;

    % 2. Bang thong ke chi tiet theo (filter, noise, level)
    summaryTbl = buildGroupSummary(T, metrics, true);

    % 3. Bang tong hop chung theo tung bo loc (gop tat ca nhieu & muc)
    overallTbl = buildGroupSummary(T, metrics, false);

    % 4. Kiem dinh cap (Wilcoxon signed-rank & paired t-test)
    if isfield(params, 'pairs') && ~isempty(params.pairs)
        pairs = params.pairs;
    else
        pairs = buildDefaultPairs(unique(T.filter, 'stable'));
    end
    pairedTbl = runPairedComparisons(T, pairs, metrics, params.alpha, params.byNoise);

    stats = struct('summary', summaryTbl, 'overall', overallTbl, 'paired', pairedTbl);

    % 5. Xuat ra file CSV neu co outDir
    if ~isempty(params.outDir)
        outDir = char(params.outDir);
        if ~exist(outDir, 'dir'), mkdir(outDir); end
        writetable(summaryTbl, fullfile(outDir, 'stats_summary.csv'));
        writetable(overallTbl, fullfile(outDir, 'stats_overall.csv'));
        writetable(pairedTbl,  fullfile(outDir, 'paired_tests.csv'));
        fprintf('Da luu cac bang thong ke va kiem dinh tai: %s\n', outDir);
    end
end

%% ===================== Chuan hoa bang dau vao =====================
function T = normalizeRawTable(rawInput, metrics)
    if isstruct(rawInput) && isfield(rawInput, 'rec')
        T = struct2table(rawInput.rec, 'AsArray', true);
    elseif isstruct(rawInput)
        T = struct2table(rawInput, 'AsArray', true);
    elseif istable(rawInput)
        T = rawInput;
    elseif (ischar(rawInput) || isstring(rawInput)) && exist(char(rawInput), 'file') == 2
        T = readtable(char(rawInput), 'TextType', 'char');
    else
        error('evalStats:InvalidInput', 'rawInput phai la output run_all, struct rec, table hoac file CSV.');
    end

    reqText = {'image', 'noise', 'filter'};
    for k = 1:numel(reqText)
        col = reqText{k};
        if ~ismember(col, T.Properties.VariableNames)
            error('evalStats:MissingColumn', 'Thieu cot bat buoc "%s" trong du lieu.', col);
        end
        if isstring(T.(col)) || iscategorical(T.(col))
            T.(col) = cellstr(T.(col));
        end
    end

    if ~ismember('level', T.Properties.VariableNames)
        T.level = ones(height(T), 1);
    end

    for k = 1:numel(metrics)
        m = metrics{k};
        if ~ismember(m, T.Properties.VariableNames)
            T.(m) = nan(height(T), 1);
        end
    end
end

%% ===================== Tong hop mean +- std =====================
function S = buildGroupSummary(T, metrics, splitByNoiseLevel)
    filters = unique(T.filter, 'stable');
    if splitByNoiseLevel
        noises = unique(T.noise, 'stable');
    else
        noises = {'ALL'};
    end

    rows = {};
    pm = char(177); % ky tu +-

    for f = 1:numel(filters)
        fname = filters{f};
        for nz = 1:numel(noises)
            nname = noises{nz};
            if splitByNoiseLevel
                selBase = strcmp(T.filter, fname) & strcmp(T.noise, nname);
                levels = unique(T.level(selBase));
            else
                selBase = strcmp(T.filter, fname);
                levels = 0;
            end

            for l = levels(:)'
                if splitByNoiseLevel
                    idx = selBase & (T.level == l);
                else
                    idx = selBase;
                end
                if ~any(idx), continue; end

                row = {fname, nname, l, nnz(idx)};
                for m = 1:numel(metrics)
                    v = T.(metrics{m})(idx);
                    v = v(isfinite(v));
                    if isempty(v)
                        mu = NaN; sd = NaN; med = NaN; strVal = 'NaN';
                    else
                        mu = mean(v);
                        if numel(v) > 1, sd = std(v); else, sd = 0; end
                        med = median(v);
                        if any(strcmp(metrics{m}, {'psnr', 'nfiq2'}))
                            strVal = sprintf('%.2f %s %.2f', mu, pm, sd);
                        else
                            strVal = sprintf('%.4f %s %.4f', mu, pm, sd);
                        end
                    end
                    row = [row, {mu, sd, med, strVal}]; %#ok<AGROW>
                end
                rows(end+1, :) = row; %#ok<AGROW>
            end
        end
    end

    varNames = {'filter', 'noise', 'level', 'n'};
    for m = 1:numel(metrics)
        mn = metrics{m};
        varNames = [varNames, {[mn '_mean'], [mn '_std'], [mn '_median'], [mn '_str']}]; %#ok<AGROW>
    end

    if isempty(rows)
        S = cell2table(cell(0, numel(varNames)), 'VariableNames', varNames);
    else
        S = cell2table(rows, 'VariableNames', varNames);
    end
end

%% ===================== Tao danh sach cap mac dinh =====================
function pairs = buildDefaultPairs(filters)
    pairs = {};
    cleanNames = regexprep(filters, '_STUB$', '');
    mainSet = {'firw', 'gabor', 'stft'};

    hasMain = ismember(cleanNames, mainSet);
    if any(hasMain)
        mainIdx = find(hasMain);
        otherIdx = find(~hasMain);
        % So sanh tung bo loc chinh voi 'none' va cac baseline
        for i = mainIdx(:)'
            for j = otherIdx(:)'
                pairs(end+1, :) = {filters{i}, filters{j}}; %#ok<AGROW>
            end
        end
        % So sanh doi mot giua 3 ho loc chinh
        for a = 1:numel(mainIdx)
            for b = (a+1):numel(mainIdx)
                pairs(end+1, :) = {filters{mainIdx(a)}, filters{mainIdx(b)}}; %#ok<AGROW>
            end
        end
    else
        % Giai doan M1: so sanh cac baseline voi 'none'
        noneIdx = find(strcmp(cleanNames, 'none'), 1);
        if ~isempty(noneIdx)
            for i = 1:numel(filters)
                if i ~= noneIdx
                    pairs(end+1, :) = {filters{i}, filters{noneIdx}}; %#ok<AGROW>
                end
            end
        end
    end
end

%% ===================== Kiem dinh cap =====================
function P = runPairedComparisons(T, pairs, metrics, alpha, byNoise)
    % Bo qua 'time' khi kiem dinh chat luong mac dinh (van co trong summary)
    testMetrics = metrics(~strcmp(metrics, 'time'));

    if byNoise
        noiseGroups = [{'ALL'}; unique(T.noise, 'stable')];
    else
        noiseGroups = {'ALL'};
    end

    keysAll = strcat(T.image, '|', T.noise, '|', arrayfun(@num2str, T.level, 'UniformOutput', false));
    rows = {};

    for p = 1:size(pairs, 1)
        fA = pairs{p, 1};
        fB = pairs{p, 2};

        for ng = 1:numel(noiseGroups)
            nGroup = noiseGroups{ng};
            if strcmp(nGroup, 'ALL')
                subMask = true(height(T), 1);
            else
                subMask = strcmp(T.noise, nGroup);
            end

            idxA = find(subMask & strcmp(T.filter, fA));
            idxB = find(subMask & strcmp(T.filter, fB));
            if isempty(idxA) || isempty(idxB), continue; end

            [commonKeys, ia, ib] = intersect(keysAll(idxA), keysAll(idxB), 'stable');
            if isempty(commonKeys), continue; end
            rowA = idxA(ia);
            rowB = idxB(ib);

            for m = 1:numel(testMetrics)
                mn = testMetrics{m};
                vA = T.(mn)(rowA);
                vB = T.(mn)(rowB);
                valid = isfinite(vA) & isfinite(vB);
                vA = vA(valid);
                vB = vB(valid);
                nPairs = numel(vA);

                if nPairs < 2
                    meanA = NaN; meanB = NaN; meanDiff = NaN; stdDiff = NaN;
                    pWil = NaN; pT = NaN; sigW = false;
                else
                    diffVec = vA - vB;
                    meanA = mean(vA);
                    meanB = mean(vB);
                    meanDiff = mean(diffVec);
                    stdDiff = std(diffVec);
                    pWil = wilcoxonSignedRank(vA, vB);
                    pT   = pairedTTest(vA, vB);
                    sigW = (pWil < alpha);
                end

                rows(end+1, :) = {fA, fB, mn, nGroup, nPairs, meanA, meanB, ...
                    meanDiff, stdDiff, pWil, pT, sigW}; %#ok<AGROW>
            end
        end
    end

    varNames = {'filterA', 'filterB', 'metric', 'noise', 'nPairs', ...
        'meanA', 'meanB', 'meanDiff', 'stdDiff', 'pWilcoxon', 'pTtest', 'sigWilcoxon'};
    if isempty(rows)
        P = cell2table(cell(0, numel(varNames)), 'VariableNames', varNames);
    else
        P = cell2table(rows, 'VariableNames', varNames);
    end
end

function p = wilcoxonSignedRank(x, y)
% Kiem dinh Wilcoxon signed-rank 2 phia (MATLAB thuan, khong can Statistics Toolbox).
    d = x(:) - y(:);
    d = d(isfinite(d) & (d ~= 0));
    n = numel(d);
    if n == 0
        p = 1.0;
        return;
    end

    absD = abs(d);
    r = tiedRanks(absD);
    Wplus = sum(r(d > 0));
    mu = n * (n + 1) / 4;

    % Tinh chinh xac cho mau nho (n <= 15) khong trung hang
    if n <= 15 && numel(unique(absD)) == n
        signs = dec2bin(0:(2^n - 1)) == '1';
        W_all = signs * (1:n)';
        p = mean(abs(W_all - mu) >= abs(Wplus - mu) - 1e-12);
        return;
    end

    % Xap xi chuan co hieu chinh trung hang (tie) va hieu chinh lien tuc
    [~, ~, grp] = unique(absD);
    counts = accumarray(grp, 1);
    tieAdj = sum(counts.^3 - counts) / 48;
    sigma = sqrt(max(n * (n + 1) * (2 * n + 1) / 24 - tieAdj, eps));
    z = max(abs(Wplus - mu) - 0.5, 0) / sigma;
    p = erfc(z / sqrt(2));
end

function r = tiedRanks(v)
    n = numel(v);
    [sv, order] = sort(v, 'ascend');
    rSorted = zeros(n, 1);
    i = 1;
    while i <= n
        j = i;
        while j < n && sv(j + 1) == sv(i)
            j = j + 1;
        end
        rSorted(i:j) = (i + j) / 2;
        i = j + 1;
    end
    r = zeros(n, 1);
    r(order) = rSorted;
end

function p = pairedTTest(x, y)
% Kiem dinh Student t ghep cap 2 phia (MATLAB thuan qua ham betainc).
    d = x(:) - y(:);
    d = d(isfinite(d));
    n = numel(d);
    if n < 2
        p = NaN;
        return;
    end
    sd = std(d);
    if sd < eps
        if abs(mean(d)) < eps, p = 1.0; else, p = 0.0; end
        return;
    end
    tstat = mean(d) / (sd / sqrt(n));
    df = n - 1;
    p = betainc(df / (df + tstat^2), df / 2, 0.5);
end
