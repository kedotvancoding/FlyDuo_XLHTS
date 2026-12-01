%% bench_gabor.m - do thoi gian filterGabor (truong hop xau nhat: dung het 144 kernel)
% Nguoi phu trach: A6 (Gabor)
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(rootDir, 'experiments'));
addpath(fullfile(rootDir, 'src', 'filters'), '-begin');
clear functions; rehash;

% Kich thuoc [hang cot] theo FVC2004 (rong x cao): DB4 = 288x384, DB3 = 300x480,
% DB2 = 328x364, DB1 = 640x480.  Sua neu anh cua nhom khac.
sizes = [384 288; 480 300; 364 328; 480 640];
nImgTotal = 540;                       % so anh nhieu theo ke hoach nhom

p = defaultGaborParams();
tb = tic;  bank = gaborBank(p);  tBank = toc(tb);
p.bank = bank;
fprintf('Dung ngan hang %d x %d kernel: %.3f s\n', p.nTheta, p.nFreq, tBank);
fprintf('%-12s %-10s %-12s %-12s %-14s\n', 'Kich thuoc', 'Che do', 'Thoi gian/s', 'So kernel', 'Uoc 540 anh/phut');

rng(3);
for k = 1:size(sizes, 1)
    H = sizes(k, 1);  W = sizes(k, 2);
    I  = rand(H, W);  mk = true(H, W);
    th = pi * rand(H, W);
    fr = p.freqRange(1) + diff(p.freqRange) * rand(H, W);   % ngau nhien: dung het kernel
    for md = 0:1
        q = p;  q.interp = (md == 1);
        t = timeit(@() filterGabor(I, mk, th, fr, q));
        if md == 0, name = 'gan nhat'; else, name = 'noi suy'; end
        fprintf('%-12s %-10s %-12.3f %-12d %-14.1f\n', sprintf('%dx%d', H, W), name, t, p.nTheta * p.nFreq, t * nImgTotal / 60);
    end
end
fprintf('DONE bench_gabor\n');
