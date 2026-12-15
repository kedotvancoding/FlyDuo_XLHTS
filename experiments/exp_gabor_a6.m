function exp_gabor_a6(part, imgs)
% EXP_GABOR_A6  Khao sat, dong bang cau hinh va phan tich van ao cho Gabor.
% Nguoi phu trach: A6 (Gabor). Chi dung 10 anh TUNING (khong dung tap test).
%   exp_gabor_a6            chay ca 3 phan
%   exp_gabor_a6(part)      part = 'mode' | 'tune' | 'oracle'
%   exp_gabor_a6(part, 1:3) chi chay mot so anh (ghi noi them vao CSV)
% Ket qua: results/gabor_tune/{mode,tune,oracle}.csv (moi dong = 1 lan loc).
% Truoc khi chay lai tu dau: xoa cac CSV cu.
if nargin < 1 || isempty(part)
    exp_gabor_a6('mode'); exp_gabor_a6('tune'); exp_gabor_a6('oracle'); return
end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src'))); addpath(fullfile(root, 'config'));
old = cd(fullfile(root, 'experiments'));       % tranh goi nham file o goc repo
back = onCleanup(@() cd(old));
assert(~isempty(strfind(which('estOrient'), fullfile('src', 'orient'))), ...
    'Dang goi nham estOrient: %s', which('estOrient'));
cfg = config();
outDir = fullfile(root, 'results', 'gabor_tune');
if ~exist(outDir, 'dir'), mkdir(outDir); end
files = readList(cfg.data.lists.tuning);
if nargin < 2, imgs = 1:numel(files); end

base = cfg.filters.gabor;
switch part
    case 'mode'                 % cach dua dap ung ve anh
        C = {setf(base, 'outputMode', 'rescale'), setf(base, 'outputMode', 'match')};
        levels = 2;  srcs = 2;
    case 'tune'                 % sigma x so huong x noi suy
        C = {};
        for mul = [0.25 0.3 0.4 0.5 0.7 1.0 1.4]
            for nT = [8 16 32]
                for itp = [0 1]
                    q = setf(base, 'sigmaMul', mul);  q.nTheta = nT;  q.interp = (itp == 1);
                    C{end+1} = q; %#ok<AGROW>
                end
            end
        end
        levels = 2;  srcs = 2;
    case 'oracle'               % cau hinh trong config: oracle va uoc luong, 3 muc
        C = {base};  levels = 1:3;  srcs = [1 2];
    otherwise
        error('exp_gabor_a6:part', 'part phai la mode, tune hoac oracle.');
end
for k = 1:numel(C)
    d = defaultGaborParams();  f = fieldnames(C{k});
    for j = 1:numel(f), d.(f{j}) = C{k}.(f{j}); end
    d.bank = gaborBank(d);  C{k} = d;
end

csv = fullfile(outDir, [part '.csv']);
isNew = ~exist(csv, 'file');
fid = fopen(csv, 'a');
if isNew
    fprintf(fid, ['image,noise,level,src,mode,sigmaMul,nTheta,interp,psnr,ssim,P,R,F1,' ...
                  'nMinu,nRef,thErrDeg,diffGood,diffBad,badFrac,time\n']);
end
types = cfg.noise.typesGrid;
for i = imgs
    img = imread(fullfile(cfg.paths.raw, files{i}));
    I = prepImage(img, 'Block', cfg.prep.Block, 'Method', cfg.prep.Method, ...
        'ThrRatio', cfg.prep.ThrRatio, 'TargetMean', cfg.prep.TargetMean, 'TargetStd', cfg.prep.TargetStd);
    mask = roiMask(I, 'Block', cfg.mask.Block, 'Method', cfg.mask.Method, 'ThrRatio', cfg.mask.ThrRatio);
    [thO, frO] = maps(I, mask, cfg);
    refM = postprocess(I, mask, cfg.post);
    ridgeRef = ridges(I);
    for t = 1:numel(types)
        type = types{t};
        typeIdx = find(strcmp(cfg.noise.typesAll, type));
        for lv = levels
            In = noisy(I, type, lv, cfg.seedFor(i, typeIdx, lv), cfg);
            [thE, frE] = maps(In, mask, cfg);
            err = abs(mod(thE - thO + pi/2, pi) - pi/2) * 180 / pi;
            for src = srcs
                if src == 1, th = thO; fr = frO; else, th = thE; fr = frE; end
                for k = 1:numel(C)
                    q = C{k};
                    t0 = tic;  E = filterGabor(In, mask, th, fr, q);  tm = toc(t0);
                    ev = evalQuality(E, I, mask);
                    m = postprocess(E, mask, cfg.post);
                    [P, R, F1] = matchMinutiae(m, refM, cfg.eval.match);
                    % van ao: ti le pixel van/nen khac anh sach, tach theo sai so huong
                    bad = mask & err > 15;  good = mask & ~bad;
                    if src == 1, bad = false(size(mask)); good = mask; end
                    df = ridges(E) ~= ridgeRef;
                    fprintf(fid, '%s,%s,%d,%d,%s,%g,%d,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%d,%d,%.3f,%.4f,%.4f,%.4f,%.4f\n', ...
                        files{i}, type, lv, src, q.outputMode, q.sigmaMul, q.nTheta, q.interp, ...
                        ev.psnr, ev.ssim, P, R, F1, size(m, 1), size(refM, 1), median(err(mask)), ...
                        mean(df(good)), mean(df(bad)), sum(bad(:)) / sum(mask(:)), tm);
                end
            end
        end
    end
    fprintf('%s [%s] xong\n', files{i}, part);
end
fclose(fid);
end

function p = setf(p, name, v)
p.(name) = v;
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
In = addNoise(I, type, cfg.noise.(type).levels(lv), seed, op);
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
