%% test_gabor_tuan2.m - kiem thu noi suy huong, sigmaMul, anh xoay (tuan 2-4)
% Nguoi phu trach: A6 (Gabor).  In 'PASS test_gabor_tuan2' neu dat.
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(rootDir, 'experiments'));
addpath(fullfile(rootDir, 'src', 'filters'), '-begin');
clear functions; rehash;
fprintf('gaborKernel dang dung: %s\n', which('gaborKernel'));
assert(contains(which('gaborKernel'), 'filters'), 'nap nham gaborKernel ngoai src/filters');

p = defaultGaborParams();  p.outputMode = 'raw';
bank = gaborBank(p);  p.bank = bank;
nT = p.nTheta;
rng(2);  M = 64;
I = rand(M);  mk = true(M);

%% (1) theta tren luoi: noi suy = gan nhat
thG = (randi(nT, M) - 1) * pi / nT;
frG = bank.freqs(randi(p.nFreq, M));
pa = p; pa.interp = false;   pb = p; pb.interp = true;
Ra = filterGabor(I, mk, thG, frG, pa);
Rb = filterGabor(I, mk, thG, frG, pb);
assert(max(abs(Ra(:) - Rb(:))) < 1e-9, '(1) interp phai trung gan nhat khi theta tren luoi');
disp('(1) theta tren luoi: DAT');

%% (2) giua hai huong: trung binh co trong so cua hai dap ung (da chia do loi)
iF0 = 5;  f0 = bank.freqs(iF0);
w = 0.25;  th = (3 + w) * pi / nT;                 % giua huong 4 va 5 (chi so 1..nT)
Rb = filterGabor(I, mk, th * ones(M), f0 * ones(M), pb);
R4 = imfilter(I, bank.kernels{4, iF0}, p.padding, 'corr') / bank.gain(4, iF0);
R5 = imfilter(I, bank.kernels{5, iF0}, p.padding, 'corr') / bank.gain(5, iF0);
Re = (1 - w) * R4 + w * R5;
assert(max(abs(Rb(:) - Re(:))) < 1e-9, '(2) noi suy giua hai huong sai');
disp('(2) giua hai huong: DAT');

%% (3) quay vong tai theta ~ pi : huong nT va huong 1
th = pi - 0.001;  u = th / (pi / nT);  w = u - floor(u);
Rb = filterGabor(I, mk, th * ones(M), f0 * ones(M), pb);
Rn = imfilter(I, bank.kernels{nT, iF0}, p.padding, 'corr') / bank.gain(nT, iF0);
R1 = imfilter(I, bank.kernels{1,  iF0}, p.padding, 'corr') / bank.gain(1,  iF0);
Re = (1 - w) * Rn + w * R1;
assert(max(abs(Rb(:) - Re(:))) < 1e-9, '(3) quay vong theta ~ pi sai');
disp('(3) quay vong: DAT');

%% (4) NaN va dau ra trong [0,1]
thN = thG;  thN(1:5, 1:5) = NaN;
frN = frG;  frN(10:12, 10:12) = NaN;
mk2 = mk;   mk2(:, 1:6) = false;
pc = defaultGaborParams();  pc.interp = true;
Ro = filterGabor(I, mk2, thN, frN, pc);
assert(all(isfinite(Ro(:))), '(4) dau ra co NaN');
assert(min(Ro(:)) >= 0 && max(Ro(:)) <= 1, '(4) dau ra ngoai [0,1]');
assert(isequal(Ro(~mk2), I(~mk2)), '(4) ngoai mat na phai giu nguyen anh dau vao');
disp('(4) NaN va [0,1]: DAT');

%% (5) kich thuoc kernel theo sigmaMul (f = 0.1)
sz = zeros(1, 3);  muls = [0.7 1.0 1.4];
for k = 1:3
    q = struct('sigmaMul', muls(k));
    sz(k) = size(gaborKernel(0, 0.1, q), 1);
end
assert(isequal(sz, [19 27 37]), '(5) kich thuoc kernel theo sigmaMul phai la 19/27/37');
disp('(5) sigmaMul: DAT');

%% (6) anh xoay: interp khong te hon gan nhat qua 0.1 dB, Gabor nang >= 8 dB
[Is, ms, ths, frs] = makeSwirl(256);
In = addNoiseAWGN(Is, 0.30, 7);
q0 = defaultGaborParams();  q0.outputMode = 'rescale';
q0.bank = gaborBank(q0);
q1 = q0;  q1.interp = true;
E0 = filterGabor(In, ms, ths, frs, q0);
E1 = filterGabor(In, ms, ths, frs, q1);
pN = psnrMask(In, Is, ms);  p0 = psnrMask(E0, Is, ms);  p1 = psnrMask(E1, Is, ms);
fprintf('Anh xoay, nhieu 0.30: nhieu %.2f | gan nhat %.2f | noi suy %.2f dB\n', pN, p0, p1);
assert(p1 > p0 - 0.1, '(6) noi suy te hon gan nhat qua 0.1 dB');
assert(p0 > pN + 8,   '(6) Gabor phai nang >= 8 dB tren anh xoay');
disp('(6) anh xoay: DAT');

%% (7) che do match va freqRange lay tu config
pm = defaultGaborParams();  pm.outputMode = 'match';
Em = filterGabor(In, ms, ths, frs, pm);
assert(isequal(Em(~ms), In(~ms)), '(7) match: ngoai mat na phai giu nguyen');
assert(abs(mean(Em(ms)) - pm.targetMean) < 0.03, '(7) match: trung binh trong mat na lech');
assert(abs(std(Em(ms)) - pm.targetStd) < 0.03, '(7) match: do lech chuan trong mat na lech');
cfg = config();
assert(isequal(pm.freqRange, cfg.freq.range), '(7) freqRange phai bang cfg.freq.range');
assert(isequal(filterGabor(In, false(size(In)), ths, frs, pm), In), '(7) mask rong phai tra lai anh vao');
disp('(7) match, freqRange, mask rong: DAT');

fprintf('PASS test_gabor_tuan2\n');
