function exp_gabor_test_ablation(split, imgs)
% EXP_GABOR_TEST_ABLATION  Ablation Gabor tren tap test (chi BAO CAO, khong dung de chon tham so).
%   Nguoi phu trach: A6 (Gabor)
%   exp_gabor_test_ablation              chay ca 30 anh test
%   exp_gabor_test_ablation('test', 1:5) chay mot so anh
%   exp_gabor_test_ablation('tuning')    cung luoi tren tap tuning (de doi chieu)
% Moi anh ghi 1 file results/gabor_ablation/<split>_<i>.csv (chay lai se ghi de).
% Cau hinh goc = cfg.filters.gabor; moi bien the chi doi 1 yeu to.
% Seed, matchStats giong run_all('FINAL') de so sanh truc tiep duoc.
if nargin < 1 || isempty(split), split = 'test'; end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src'))); addpath(fullfile(root, 'config'), '-end');
cfg = config();
files = readList(cfg.data.lists.(split));
if nargin < 2 || isempty(imgs), imgs = 1:numel(files); end
outDir = fullfile(root, 'results', 'gabor_ablation');
if ~exist(outDir, 'dir'), mkdir(outDir); end

% {ten, nhom, sigmaMul, nTheta, interp, nguon theta, nguon f}   1 = anh sach (oracle), 2 = uoc luong
m0 = cfg.filters.gabor.sigmaMul;  n0 = cfg.filters.gabor.nTheta;  i0 = cfg.filters.gabor.interp;
V = {'base', 'base', m0, n0, i0, 2, 2};
for mul = setdiff([0.25 0.3 0.4 0.5 0.7 1.0], m0)
    V(end+1, :) = {sprintf('sigma_%g', mul), 'sigma', mul, n0, i0, 2, 2}; %#ok<AGROW>
end
for nT = setdiff([8 16 32], n0)
    V(end+1, :) = {sprintf('ntheta_%d', nT), 'ntheta', m0, nT, i0, 2, 2}; %#ok<AGROW>
end
V(end+1, :) = {'no_interp', 'interp', m0, n0, ~i0, 2, 2};
V(end+1, :) = {'oracle_both',  'oracle', m0, n0, i0, 1, 1};
V(end+1, :) = {'oracle_theta', 'oracle', m0, n0, i0, 1, 2};
V(end+1, :) = {'oracle_freq',  'oracle', m0, n0, i0, 2, 1};

P = cell(1, size(V, 1));
for k = 1:size(V, 1)
    q = defaultGaborParams();  f = fieldnames(cfg.filters.gabor);
    for j = 1:numel(f), q.(f{j}) = cfg.filters.gabor.(f{j}); end
    q.sigmaMul = V{k, 3};  q.nTheta = V{k, 4};  q.interp = V{k, 5};
    q.bank = gaborBank(q);  P{k} = q;
end

types = cfg.noise.typesGrid;
for i = imgs
    I = prepImage(imread(fullfile(cfg.paths.raw, files{i})), 'Block', cfg.prep.Block, ...
        'Method', cfg.prep.Method, 'ThrRatio', cfg.prep.ThrRatio, ...
        'TargetMean', cfg.prep.TargetMean, 'TargetStd', cfg.prep.TargetStd);
    mask = roiMask(I, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, 'ThrRatio', cfg.mask.ThrRatio);
    [thO, frO] = maps(I, mask, cfg);
    ref = postprocess(I, mask, cfg.post);
    rRef = ridges(I);
    fid = fopen(fullfile(outDir, sprintf('%s_%02d.csv', split, i)), 'w');
    fprintf(fid, ['image,noise,level,variant,group,sigmaMul,nTheta,interp,psnr,ssim,P,R,F1,' ...
                  'nMinu,nRef,thErrDeg,diffGood,diffBad,badFrac,time\n']);
    for t = 1:numel(types)
        type = types{t};
        typeIdx = find(strcmp(cfg.noise.typesAll, type));
        for lv = 1:cfg.noise.nLevels
            In = noisy(I, type, lv, cfg.seedFor(i, typeIdx, lv), cfg);
            [thE, frE] = maps(In, mask, cfg);
            err = abs(mod(thE - thO + pi/2, pi) - pi/2) * 180 / pi;
            score(fid, files{i}, type, lv, {'noisy', 'noisy', 0, 0, 0}, In, I, mask, ref, rRef, ...
                  err, median(err(mask)), 0, cfg);
            for k = 1:size(V, 1)
                if V{k, 6} == 1, th = thO; e = zeros(size(err)); else, th = thE; e = err; end
                if V{k, 7} == 1, fr = frO; else, fr = frE; end
                t0 = tic;
                E = filterGabor(In, mask, th, fr, P{k});
                E = min(max(matchStats(E, mask, cfg.prep.TargetMean, cfg.prep.TargetStd), 0), 1);
                tm = toc(t0);
                score(fid, files{i}, type, lv, V(k, 1:5), E, I, mask, ref, rRef, ...
                      e, median(e(mask)), tm, cfg);
            end
            % FIR-W (cau hinh hien tai cua A5) tren cung anh nhieu, de so voi Gabor
            t0 = tic;
            E = filterFIRW(In, mask, thE, frE, cfg.filters.firw);
            E = min(max(matchStats(E, mask, cfg.prep.TargetMean, cfg.prep.TargetStd), 0), 1);
            score(fid, files{i}, type, lv, {'firw', 'firw', 0, cfg.filters.firw.nTheta, 0}, E, I, mask, ...
                  ref, rRef, err, median(err(mask)), toc(t0), cfg);
        end
    end
    fclose(fid);
    fprintf('[%s %d] %s xong\n', split, i, files{i});
end
end

function score(fid, name, type, lv, v, E, I, mask, ref, rRef, err, medErr, tm, cfg)
ev = evalQuality(E, I, mask);
m = postprocess(E, mask, cfg.post);
[P, R, F1] = matchMinutiae(m, ref, cfg.eval.match);
% van ao: ti le pixel van/nen khac anh sach, tach theo sai so huong > 15 do
bad = mask & err > 15;  good = mask & ~bad;
df = ridges(E) ~= rRef;
db = NaN;  dg = NaN;
if any(bad(:)), db = mean(df(bad)); end
if any(good(:)), dg = mean(df(good)); end
fprintf(fid, '%s,%s,%d,%s,%s,%g,%d,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%d,%d,%.3f,%.4f,%.4f,%.4f,%.4f\n', ...
    name, type, lv, v{1}, v{2}, v{3}, v{4}, v{5}, ev.psnr, ev.ssim, P, R, F1, ...
    size(m, 1), size(ref, 1), medErr, dg, db, sum(bad(:)) / sum(mask(:)), tm);
end

function B = ridges(I)
B = ~imbinarize(I, adaptthresh(I, 0.5, 'ForegroundPolarity', 'dark'));
end

function [th, fr] = maps(I, mask, cfg)
th = mod(estOrient(I, mask, cfg.orient), pi);
fr = estFreq(I, mask, th, cfg.freq);
end

function In = noisy(I, type, lv, seed, cfg)
op = struct();
if strcmp(type, 'blur'), op.contrast = cfg.noise.blur.contrast(lv); end
if strcmp(type, 'periodic')
    op.fIn = cfg.noise.periodic.fIn;  op.fOut = cfg.noise.periodic.fOut;
    op.angle = cfg.noise.periodic.angle;
end
In = min(max(addNoise(I, type, cfg.noise.(type).levels(lv), seed, op), 0), 1);
end

function files = readList(listFile)
L = strsplit(strrep(fileread(listFile), char(13), ''), char(10));
files = {};  on = false;
for k = 1:numel(L)
    s = strsplit(L{k}, ',');  s = strtrim(s{1});
    if on && ~isempty(s), files{end+1} = s; end %#ok<AGROW>
    if any(strcmpi(s, {'filename', 'file', 'name'})), on = true; end
end
end
