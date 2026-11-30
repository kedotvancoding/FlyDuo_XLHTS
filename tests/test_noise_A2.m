function test_noise_A2()
%TEST_NOISE_A2 Kiem thu bo sinh nhieu (typesAll x 3 muc) tren anh that cua A2.
    root = fullfile(fileparts(mfilename('fullpath')), '..');
    addpath(fullfile(root, 'src', 'noise'));
    cfg = loadCfg(root);

    types = {'awgn','saltpepper','speckle','blur','background','periodic','dry'};
    if isfield(cfg, 'noise') && isfield(cfg.noise, 'typesAll')
        types = cfg.noise.typesAll;
    end

    files = findImages(fullfile(root, 'data', 'raw'), 3);
    assert(~isempty(files), ['Khong thay anh trong data/raw. ' ...
        'Bo 2-3 anh cua A2 vao do roi chay lai.']);

    outDir = fullfile(root, 'results', 'M1');
    if ~exist(outDir, 'dir'), mkdir(outDir); end

    rows = {};
    for f = 1:numel(files)
        I = loadClean(files{f});
        [~, nm] = fileparts(files{f});
        bank = genNoisyBank(I, nm, cfg, types);

        % 1. Du so anh, dung dinh dang, nam trong [0,1]
        assert(numel(bank) == 3 * numel(types), 'Sai so anh nhieu');
        for k = 1:numel(bank)
            assert(isequal(size(bank(k).img), size(I)));
            assert(all(bank(k).img(:) >= 0 & bank(k).img(:) <= 1));
        end

        % 2. Tai lap
        bank2 = genNoisyBank(I, nm, cfg, types);
        for k = 1:numel(bank)
            assert(isequal(bank(k).img, bank2(k).img), 'Khong tai lap duoc');
        end

        % 3. Moi (loai, muc) co seed rieng
        assert(numel(unique([bank.seed])) == numel(bank), 'Seed bi trung');

        % 4. Muc nhieu tang thi sai so tang
        for t = 1:numel(types)
            sel = bank(strcmp({bank.type}, types{t}));
            m = arrayfun(@(b) mean((b.img(:) - I(:)).^2), sel);
            assert(issorted(m, 'strictascend'), ...
                'MSE khong tang theo muc: %s / %s', nm, types{t});
        end

        % 5. Salt & pepper: ty le pixel bi doi ~ d
        sp = bank(strcmp({bank.type}, 'saltpepper'));
        for k = 1:numel(sp)
            hit = (sp(k).img ~= I);
            assert(abs(mean(hit(:)) - sp(k).level) < 0.02, 'Mat do S&P sai');
        end

        for k = 1:numel(bank)
            mse  = mean((bank(k).img(:) - I(:)).^2);
            rows(end+1, :) = {nm, bank(k).type, bank(k).level, bank(k).seed, ...
                              mse, 10*log10(1/mse)}; %#ok<AGROW>
        end
    end

    T = cell2table(rows, 'VariableNames', ...
        {'image', 'type', 'level', 'seed', 'MSE', 'PSNR_dB'});
    disp(T);
    writetable(T, fullfile(outDir, 'noise_levels_table.csv'));

    % Hinh: anh + pho cua anh dau tien
    I0 = loadClean(files{1});
    [~, nm0] = fileparts(files{1});
    bank = genNoisyBank(I0, nm0, cfg, types);
    R = numel(types);
    figI = figure('Name', 'Anh nhieu', 'Position', [50 50 1000 220*R]);
    figS = figure('Name', 'Pho nhieu', 'Position', [50 50 1000 220*R]);
    for r = 1:R
        sel = bank(strcmp({bank.type}, types{r}));
        figure(figI); subplot(R, 4, (r-1)*4 + 1); imshow(I0); title('Sach');
        figure(figS); subplot(R, 4, (r-1)*4 + 1); spectrum2D(I0, 'Title', 'Pho: sach');
        for j = 1:3
            ttl = sprintf('%s %.2f', types{r}, sel(j).level);
            figure(figI); subplot(R, 4, (r-1)*4 + 1 + j);
            imshow(sel(j).img); title(ttl);
            figure(figS); subplot(R, 4, (r-1)*4 + 1 + j);
            spectrum2D(sel(j).img, 'Title', ['Pho: ' ttl]);
        end
    end
    saveas(figI, fullfile(outDir, 'noise_levels_images.png'));
    saveas(figS, fullfile(outDir, 'noise_levels_spectrum.png'));

    disp('test_noise_A2: TAT CA DEU DAT');
end

function cfg = loadCfg(root)
    cfgDir = fullfile(root, 'config');
    if exist(cfgDir, 'dir'), addpath(cfgDir); end
    cfg = struct();
    try
        cfg = config();                 % config.m la ham
    catch
        try
            config;                     % config.m la script, tao bien cfg
            if ~exist('cfg', 'var') || ~isstruct(cfg), cfg = struct(); end
        catch
            cfg = struct();
        end
    end
end

function I = loadClean(p)
    % Neu A2 da co prepImage thi nen thay bang prepImage cho dung quy uoc nhom
    I = imread(p);
    if size(I, 3) == 3, I = rgb2gray(I); end
    I = min(max(im2double(I), 0), 1);
end

function files = findImages(folder, n)
    files = {};
    if ~exist(folder, 'dir'), return; end
    d = dir(fullfile(folder, '**', '*.*'));
    d = d(~[d.isdir]);
    [~, ~, ext] = cellfun(@fileparts, {d.name}, 'UniformOutput', false);
    d = d(ismember(lower(ext), {'.png','.jpg','.jpeg','.bmp','.tif','.tiff'}));
    n = min(n, numel(d));
    files = arrayfun(@(x) fullfile(x.folder, x.name), d(1:n), 'UniformOutput', false);
end