%% exp_gabor_ablation.m - khao sat sigma, so huong, noi suy, gainComp tren anh xoay (tong hop)
% Nguoi phu trach: A6 (Gabor)
% Luoi: sigmaMul {0.7,1,1.4} x nTheta {8,16,32} x {oracle, uoc luong} x {gan nhat, noi suy}
% "Uoc luong" chi uoc luong theta (Sobel + tensor); tan so lay oracle.
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(rootDir, 'experiments'));
addpath(fullfile(rootDir, 'src', 'filters'), '-begin');
clear functions; rehash;

sigmaN = 0.30;  seeds = [11 12 13];
mulList = [0.7 1.0 1.4];  nThList = [8 16 32];

[Ic, mk, thO, frO] = makeSwirl(256);
nS = numel(seeds);
Ins = cell(1, nS);  thE = cell(1, nS);  errDeg = zeros(1, nS);  pN = zeros(1, nS);
for s = 1:nS
    Ins{s} = addNoiseAWGN(Ic, sigmaN, seeds(s));
    thE{s} = estOrientSobel(Ins{s});
    errDeg(s) = angErrDeg(thE{s}, thO, mk);
    pN(s) = psnrMask(Ins{s}, Ic, mk);
end
fprintf('Nhieu AWGN %.2f: PSNR nhieu %.2f dB ; loi huong uoc luong %.2f do\n', sigmaN, mean(pN), mean(errDeg));

fprintf('\n%-8s %-7s %-9s %-9s %-10s\n', 'sigmaMul', 'nTheta', 'huong', 'loc', 'PSNR (dB)');
for im = 1:numel(mulList)
    for it = 1:numel(nThList)
        p = defaultGaborParams();
        p.sigmaMul = mulList(im);  p.nTheta = nThList(it);
        p.bank = gaborBank(p);
        for src = 1:2                      % 1 = oracle, 2 = uoc luong
            for itp = 0:1
                q = p;  q.interp = (itp == 1);
                v = zeros(1, nS);
                for s = 1:nS
                    if src == 1, th = thO; else, th = thE{s}; end
                    E = filterGabor(Ins{s}, mk, th, frO, q);
                    v(s) = psnrMask(E, Ic, mk);
                end
                if src == 1, sn = 'oracle'; else, sn = 'uoc luong'; end
                if itp == 0, mn = 'gan nhat'; else, mn = 'noi suy'; end
                fprintf('%-8.1f %-7d %-9s %-9s %-10.2f\n', mulList(im), nThList(it), sn, mn, mean(v));
            end
        end
    end
end

%% bat/tat gainComp (cau hinh mac dinh, oracle)
fprintf('\ngainComp (nhieu %.2f, oracle, gan nhat):\n', sigmaN);
for gc = [true false]
    p = defaultGaborParams();  p.gainComp = gc;  p.bank = gaborBank(p);
    v = zeros(1, nS);
    for s = 1:nS
        v(s) = psnrMask(filterGabor(Ins{s}, mk, thO, frO, p), Ic, mk);
    end
    fprintf('  gainComp = %d : %.2f dB\n', gc, mean(v));
end

%% theo muc nhieu (cau hinh mac dinh): gan nhat vs noi suy
fprintf('\nTheo muc nhieu (oracle):\n%-8s %-10s %-10s %-10s\n', 'sigmaN', 'nhieu', 'gan nhat', 'noi suy');
p = defaultGaborParams();  p.bank = gaborBank(p);
for sg = [0.20 0.30 0.40]
    In = addNoiseAWGN(Ic, sg, 21);
    q1 = p;  q1.interp = true;
    fprintf('%-8.2f %-10.2f %-10.2f %-10.2f\n', sg, psnrMask(In, Ic, mk), ...
        psnrMask(filterGabor(In, mk, thO, frO, p), Ic, mk), ...
        psnrMask(filterGabor(In, mk, thO, frO, q1), Ic, mk));
end
fprintf('DONE exp_gabor_ablation\n');
