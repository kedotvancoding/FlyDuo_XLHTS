% PLOTEVALRESULTS Ve bieu do danh gia theo loai/muc nhieu, thoi gian chay va xuat bang M3.
% Chu ky: out = plotEvalResults(rawInput, params)
% Dau vao:
%   rawInput : 1 trong 4 dang:
%                - struct ket qua tra ve tu run_all() (co truong .rec)
%                - struct array rec
%                - table ket qua tho
%                - duong dan file raw_results.csv
%   params   : (tuy chon) struct cau hinh:
%                .outDir   - thu muc luu hinh va bang (mac dinh 'results/M3')
%                .metrics  - cell array chi so ve theo nhieu (mac dinh {'psnr','ssim','F1'})
%                .visible  - 'on' hoac 'off' hien thi cua so hinh (mac dinh 'on')
%                .saveFig  - true/false luu them file .fig (mac dinh false)
% Dau ra:
%   out      : struct gom .figFiles (danh sach file anh da luu) va .tableFiles
% Nguoi phu trach: A8 - Le Duc

function out = plotEvalResults(rawInput, params)
    rootDir = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    if nargin < 2 || isempty(params)
        params = struct();
    end
    if ~isfield(params, 'outDir') || isempty(params.outDir)
        params.outDir = fullfile(rootDir, 'results', 'M3');
    end
    if ~isfield(params, 'metrics') || isempty(params.metrics)
        params.metrics = {'psnr', 'ssim', 'F1'};
    end
    if ~isfield(params, 'visible') || isempty(params.visible)
        params.visible = 'on';
    end
    if ~isfield(params, 'saveFig') || isempty(params.saveFig)
        params.saveFig = false;
    end

    outDir = char(params.outDir);
    figDir = fullfile(outDir, 'figures');
    if ~exist(outDir, 'dir'), mkdir(outDir); end
    if ~exist(figDir, 'dir'), mkdir(figDir); end

    T = loadRawAsTable(rawInput);
    filters = unique(T.filter, 'stable');
    noises  = unique(T.noise,  'stable');

    figFiles   = {};
    tableFiles = {};

    % 1. Bieu do duong (mean +- std) theo loai nhieu va muc nhieu cho tung chi so
    for m = 1:numel(params.metrics)
        metric = params.metrics{m};
        if ~ismember(metric, T.Properties.VariableNames), continue; end
        if ~any(isfinite(T.(metric))), continue; end

        fPath = plotMetricByNoise(T, filters, noises, metric, figDir, params);
        figFiles{end+1, 1} = fPath; %#ok<AGROW>

        % Xuat kem bang pivot mean +- std (hang = bo loc, cot = nhieu_muc)
        tPath = exportPivotMetricTable(T, filters, noises, metric, outDir);
        tableFiles{end+1, 1} = tPath; %#ok<AGROW>
    end

    % 2. Bieu do cot tong hop so sanh cac bo loc (PSNR, SSIM, F1, F1type)
    fOverall = plotOverallBars(T, filters, figDir, params);
    if ~isempty(fOverall)
        figFiles{end+1, 1} = fOverall;
    end

    % 3. Bieu do thoi gian chay trung binh (ms) theo bo loc
    if ismember('time', T.Properties.VariableNames) && any(isfinite(T.time))
        fTime = plotRuntimeBars(T, filters, figDir, params);
        figFiles{end+1, 1} = fTime;
    end

    % 4. Bieu do NFIQ2 (neu co du lieu hop le)
    if ismember('nfiq2', T.Properties.VariableNames) && any(isfinite(T.nfiq2))
        fNfiq = plotNFIQ2Comparison(T, filters, noises, figDir, params);
        if ~isempty(fNfiq)
            figFiles{end+1, 1} = fNfiq;
        end
    end

    out = struct('figFiles', {figFiles}, 'tableFiles', {tableFiles}, 'outDir', outDir);
    fprintf('Da xuat %d bieu do va %d bang bao cao tai: %s\n', ...
        numel(figFiles), numel(tableFiles), outDir);
end

%% ===================== Bieu do theo loai & muc nhieu =====================
function fPath = plotMetricByNoise(T, filters, noises, metric, figDir, params)
    nNoise = numel(noises);
    nCols  = min(nNoise, 3);
    nRows  = ceil(nNoise / nCols);

    fig = figure('Visible', params.visible, 'Color', 'w', ...
        'Position', [80, 80, 380*nCols, 310*nRows]);
    colors = lines(max(numel(filters), 7));
    markers = {'o', 's', '^', 'd', 'v', 'p', 'h', '>', '<'};

    [yTitle, niceName] = metricLabels(metric);
    legendHandles = gobjects(0);
    legendLabels  = {};

    for nz = 1:nNoise
        ax = subplot(nRows, nCols, nz);
        hold(ax, 'on');
        nname = noises{nz};
        subN = T(strcmp(T.noise, nname), :);
        levels = sort(unique(subN.level));

        for f = 1:numel(filters)
            fname = filters{f};
            mu = nan(size(levels));
            sd = nan(size(levels));
            for l = 1:numel(levels)
                v = subN.(metric)(strcmp(subN.filter, fname) & (subN.level == levels(l)));
                v = v(isfinite(v));
                if ~isempty(v)
                    mu(l) = mean(v);
                    if numel(v) > 1, sd(l) = std(v); else, sd(l) = 0; end
                end
            end

            mk = markers{mod(f-1, numel(markers)) + 1};
            lw = 1.4;
            if any(strcmp(regexprep(fname, '_STUB$', ''), {'firw', 'gabor', 'stft'}))
                lw = 2.1; % to dam 3 ho loc chinh
            end

            h = errorbar(ax, levels, mu, sd, ['-' mk], ...
                'Color', colors(f, :), 'LineWidth', lw, 'MarkerSize', 6, ...
                'MarkerFaceColor', colors(f, :), 'CapSize', 4);

            if nz == 1
                legendHandles(end+1) = h; %#ok<AGROW>
                legendLabels{end+1}  = strrep(fname, '_', '\_'); %#ok<AGROW>
            end
        end

        grid(ax, 'on');
        box(ax, 'on');
        xticks(ax, levels);
        xlabel(ax, 'Muc nhieu (Level)');
        ylabel(ax, yTitle);
        title(ax, sprintf('Nhieu: %s', upper(nname)), 'Interpreter', 'none');
    end

    if ~isempty(legendHandles)
        lgd = legend(legendHandles, legendLabels, 'Orientation', 'horizontal');
        lgd.Position = [0.12, 0.01, 0.76, 0.04];
    end
    sgtitle(sprintf('So sanh %s theo loai va muc nhieu (mean \\pm std)', niceName), 'FontWeight', 'bold');

    fPath = fullfile(figDir, sprintf('fig_%s_by_noise.png', metric));
    saveFigureClean(fig, fPath, params.saveFig);
end

%% ===================== Bieu do tong hop cac bo loc =====================
function fPath = plotOverallBars(T, filters, figDir, params)
    cand = {'psnr', 'ssim', 'F1', 'F1type'};
    avail = cand(ismember(cand, T.Properties.VariableNames));
    if isempty(avail), fPath = ''; return; end

    nM = numel(avail);
    fig = figure('Visible', params.visible, 'Color', 'w', ...
        'Position', [100, 100, 340*nM, 360]);
    colors = lines(max(numel(filters), 7));
    xLabels = cellfun(@(s) strrep(s, '_', '\_'), filters, 'UniformOutput', false);

    for m = 1:nM
        ax = subplot(1, nM, m);
        hold(ax, 'on');
        mn = avail{m};
        mu = nan(numel(filters), 1);
        sd = nan(numel(filters), 1);

        for f = 1:numel(filters)
            v = T.(mn)(strcmp(T.filter, filters{f}));
            v = v(isfinite(v));
            if ~isempty(v)
                mu(f) = mean(v);
                if numel(v) > 1, sd(f) = std(v); else, sd(f) = 0; end
            end
        end

        for f = 1:numel(filters)
            bar(ax, f, mu(f), 0.65, 'FaceColor', colors(f, :), 'EdgeColor', 'none');
        end
        errorbar(ax, 1:numel(filters), mu, sd, 'k.', 'LineWidth', 1.2, 'CapSize', 5);

        [yTitle, niceName] = metricLabels(mn);
        xticks(ax, 1:numel(filters));
        xticklabels(ax, xLabels);
        xtickangle(ax, 30);
        ylabel(ax, yTitle);
        title(ax, niceName);
        grid(ax, 'on');
        box(ax, 'on');
    end

    sgtitle('Tong hop chi so chat luong trung binh theo bo loc', 'FontWeight', 'bold');
    fPath = fullfile(figDir, 'fig_overall_comparison.png');
    saveFigureClean(fig, fPath, params.saveFig);
end

%% ===================== Bieu do thoi gian chay =====================
function fPath = plotRuntimeBars(T, filters, figDir, params)
    fig = figure('Visible', params.visible, 'Color', 'w', 'Position', [120, 120, 680, 380]);
    ax = axes(fig);
    hold(ax, 'on');
    colors = lines(max(numel(filters), 7));
    xLabels = cellfun(@(s) strrep(s, '_', '\_'), filters, 'UniformOutput', false);

    muMs = nan(numel(filters), 1);
    sdMs = nan(numel(filters), 1);
    for f = 1:numel(filters)
        v = T.time(strcmp(T.filter, filters{f})) * 1000; % doi sang ms
        v = v(isfinite(v));
        if ~isempty(v)
            muMs(f) = mean(v);
            if numel(v) > 1, sdMs(f) = std(v); else, sdMs(f) = 0; end
        end
    end

    for f = 1:numel(filters)
        bar(ax, f, muMs(f), 0.6, 'FaceColor', colors(f, :), 'EdgeColor', 'none');
        if isfinite(muMs(f))
            text(ax, f, muMs(f) + max(sdMs(f), 0) + 0.02*max(muMs), ...
                sprintf('%.1f', muMs(f)), 'HorizontalAlignment', 'center', 'FontSize', 8.5);
        end
    end
    errorbar(ax, 1:numel(filters), muMs, sdMs, 'k.', 'LineWidth', 1.2, 'CapSize', 5);

    xticks(ax, 1:numel(filters));
    xticklabels(ax, xLabels);
    xtickangle(ax, 25);
    ylabel(ax, 'Thoi gian xu ly trung binh (ms / anh)');
    title(ax, 'So sanh toc do thuc thi giua cac bo loc (mean \pm std)', 'FontWeight', 'bold');
    grid(ax, 'on');
    box(ax, 'on');

    fPath = fullfile(figDir, 'fig_runtime.png');
    saveFigureClean(fig, fPath, params.saveFig);
end

%% ===================== Bieu do NFIQ2 =====================
function fPath = plotNFIQ2Comparison(T, filters, noises, figDir, params)
    fig = figure('Visible', params.visible, 'Color', 'w', 'Position', [140, 140, 720, 380]);
    ax = axes(fig);
    hold(ax, 'on');
    colors = lines(max(numel(filters), 7));

    nNoise = numel(noises);
    nFilt  = numel(filters);
    muMat  = nan(nNoise, nFilt);
    sdMat  = nan(nNoise, nFilt);

    for nz = 1:nNoise
        for f = 1:nFilt
            v = T.nfiq2(strcmp(T.noise, noises{nz}) & strcmp(T.filter, filters{f}));
            v = v(isfinite(v));
            if ~isempty(v)
                muMat(nz, f) = mean(v);
                if numel(v) > 1, sdMat(nz, f) = std(v); else, sdMat(nz, f) = 0; end
            end
        end
    end

    b = bar(ax, muMat, 'grouped');
    for f = 1:nFilt
        b(f).FaceColor = colors(f, :);
        b(f).EdgeColor = 'none';
        xPos = b(f).XEndPoints;
        errorbar(ax, xPos, muMat(:, f), sdMat(:, f), 'k.', 'LineWidth', 1.0, 'CapSize', 3);
    end

    xticks(ax, 1:nNoise);
    xticklabels(ax, noises);
    ylabel(ax, 'Diem chat luong NFIQ2 (0 - 100)');
    title(ax, 'Diem NFIQ2 truoc va sau khi loc theo loai nhieu', 'FontWeight', 'bold');
    legend(cellfun(@(s) strrep(s, '_', '\_'), filters, 'UniformOutput', false), 'Location', 'best');
    grid(ax, 'on');
    box(ax, 'on');

    fPath = fullfile(figDir, 'fig_nfiq2.png');
    saveFigureClean(fig, fPath, params.saveFig);
end

%% ===================== Xuat bang pivot CSV cho bao cao =====================
function tPath = exportPivotMetricTable(T, filters, noises, metric, outDir)
    pm = char(177);
    colHeaders = {'filter'};
    colSpecs = {};
    for nz = 1:numel(noises)
        levels = sort(unique(T.level(strcmp(T.noise, noises{nz}))));
        for l = levels(:)'
            colHeaders{end+1} = sprintf('%s_L%d', noises{nz}, l); %#ok<AGROW>
            colSpecs(end+1, :) = {noises{nz}, l}; %#ok<AGROW>
        end
    end
    colHeaders{end+1} = 'OVERALL';

    rows = cell(numel(filters), numel(colHeaders));
    for f = 1:numel(filters)
        fname = filters{f};
        rows{f, 1} = fname;
        for c = 1:size(colSpecs, 1)
            v = T.(metric)(strcmp(T.filter, fname) & ...
                strcmp(T.noise, colSpecs{c, 1}) & (T.level == colSpecs{c, 2}));
            v = v(isfinite(v));
            rows{f, c + 1} = formatMeanStd(v, metric, pm);
        end
        vAll = T.(metric)(strcmp(T.filter, fname));
        vAll = vAll(isfinite(vAll));
        rows{f, end} = formatMeanStd(vAll, metric, pm);
    end

    P = cell2table(rows, 'VariableNames', matlab.lang.makeValidName(colHeaders));
    tPath = fullfile(outDir, sprintf('table_%s_by_noise.csv', metric));
    writetable(P, tPath);
end

function s = formatMeanStd(v, metric, pm)
    if isempty(v)
        s = 'NaN';
        return;
    end
    mu = mean(v);
    if numel(v) > 1, sd = std(v); else, sd = 0; end
    if any(strcmp(metric, {'psnr', 'nfiq2'}))
        s = sprintf('%.2f %s %.2f', mu, pm, sd);
    else
        s = sprintf('%.4f %s %.4f', mu, pm, sd);
    end
end

function [yTitle, niceName] = metricLabels(metric)
    switch metric
        case 'psnr',   yTitle = 'PSNR (dB)';             niceName = 'PSNR';
        case 'ssim',   yTitle = 'SSIM';                  niceName = 'SSIM';
        case 'P',      yTitle = 'Precision';             niceName = 'Precision';
        case 'R',      yTitle = 'Recall';                niceName = 'Recall';
        case 'F1',     yTitle = 'F1-score';              niceName = 'F1 Minutiae';
        case 'F1type', yTitle = 'F1-score (co xet loai)';niceName = 'F1 Minutiae (co loai)';
        case 'nfiq2',  yTitle = 'Diem NFIQ2';            niceName = 'NFIQ2';
        otherwise,     yTitle = metric;                  niceName = metric;
    end
end

function saveFigureClean(fig, pngPath, saveFig)
    if exist('exportgraphics', 'file') == 2
        exportgraphics(fig, pngPath, 'Resolution', 200);
    else
        saveas(fig, pngPath);
    end
    if saveFig
        [p, n, ~] = fileparts(pngPath);
        savefig(fig, fullfile(p, [n '.fig']));
    end
end

function T = loadRawAsTable(rawInput)
    if isstruct(rawInput) && isfield(rawInput, 'rec')
        T = struct2table(rawInput.rec, 'AsArray', true);
    elseif isstruct(rawInput)
        T = struct2table(rawInput, 'AsArray', true);
    elseif istable(rawInput)
        T = rawInput;
    elseif (ischar(rawInput) || isstring(rawInput)) && exist(char(rawInput), 'file') == 2
        T = readtable(char(rawInput), 'TextType', 'char');
    else
        error('plotEvalResults:InvalidInput', 'rawInput phai la output run_all, struct rec, table hoac file CSV.');
    end

    for k = {'image', 'noise', 'filter'}
        col = k{1};
        if isstring(T.(col)) || iscategorical(T.(col))
            T.(col) = cellstr(T.(col));
        end
    end
    if ~ismember('level', T.Properties.VariableNames)
        T.level = ones(height(T), 1);
    end
end
