function plotNoiseSpectra(I, label, imgIdx, cfg, outDir, types)
%PLOTNOISESPECTRA Hinh pho bien do 2D theo tung loai nhieu, luu PNG vao outDir.
%   plotNoiseSpectra(I, label, imgIdx, cfg, outDir, types)
%
%   I      : anh sach double [0,1]
%   label  : chuoi ten anh dung dat ten file (vd '101_5')
%   imgIdx : so thu tu anh trong danh sach (de seed trung voi run_all)
%   types  : cell loai nhieu (mac dinh cfg.noise.typesAll)
%   Dau ra (trong outDir):
%     spectrum_<loai>_<label>.png      hang tren: anh (sach + cac muc); hang duoi: pho 2D.
%                                      Nhieu tuan hoan: vong tron do = dinh ly thuyet.
%     spectrum_overview_<label>.png    sach + moi loai o muc 2, de dua vao bao cao.
%   Nguoi phu trach: A3 (Minh Duc)

    if nargin < 6 || isempty(types), types = cfg.noise.typesAll; end
    if ~exist(outDir, 'dir'), mkdir(outDir); end

    % 1. Moi loai nhieu 1 hinh
    for t = 1:numel(types)
        ty   = types{t};
        bank = genNoisyBank(I, imgIdx, cfg, {ty});
        imgs  = [{I}, {bank.img}];
        names = [{'Sach'}, arrayfun(@(b) sprintf('%s %.2g', ty, b.level), ...
                                    bank, 'UniformOutput', false)];
        K = numel(imgs);
        fig = figure('Visible', 'off', 'Position', [50 50 320*K 640]);
        for k = 1:K
            subplot(2, K, k);     imshow(imgs{k}); title(names{k}, 'Interpreter', 'none');
            subplot(2, K, k + K); spectrum2D(imgs{k}, 'Title', ['Pho: ' names{k}]);
            if strcmp(ty, 'periodic') && k > 1
                Pk = noisePeaks(cfg, size(I));
                hold on;
                plot([Pk.fx], [Pk.fy], 'ro', 'MarkerSize', 12, 'LineWidth', 1.2);
                hold off;
            end
        end
        saveas(fig, fullfile(outDir, sprintf('spectrum_%s_%s.png', ty, label)));
        close(fig);
    end

    % 2. Hinh tong quan: sach + moi loai o muc 2
    bank = genNoisyBank(I, imgIdx, cfg, types);
    nL   = max([bank.levelIdx]);
    lvS  = min(2, nL);
    sel  = bank([bank.levelIdx] == lvS);
    imgs  = [{I}, {sel.img}];
    names = [{'Sach'}, arrayfun(@(b) sprintf('%s %.2g', b.type, b.level), ...
                                sel, 'UniformOutput', false)];
    K = numel(imgs);
    fig = figure('Visible', 'off', 'Position', [50 50 240*K 520]);
    for k = 1:K
        subplot(2, K, k);     imshow(imgs{k}); title(names{k}, 'Interpreter', 'none');
        subplot(2, K, k + K); spectrum2D(imgs{k}, 'Title', '');
    end
    saveas(fig, fullfile(outDir, sprintf('spectrum_overview_%s.png', label)));
    close(fig);
end
