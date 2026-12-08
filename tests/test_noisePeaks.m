% TEST_NOISEPEAKS  Dinh pho cua nhieu tuan hoan: giai tich dung cong thuc, 'detect' trung giai tich.
% In PASS hoac bao loi. Nguoi phu trach: A3 (Minh Duc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));

sz  = [256 256];
cfg = struct('noise', struct('periodic', struct('fIn', 0.11, 'fOut', 0.30, 'angle', pi/4)));

%% 1. Giai tich: 4 dinh (2 cap), 2 dinh notch dung cong thuc f*(cos, sin)
[P, peaks] = noisePeaks(cfg, sz);
assert(numel(P) == 4, 'Phai co 4 dinh (+-f cho 2 song)');
assert(isequal(size(peaks), [2 2]), 'peaks phai la 2 x 2');
expect = [0.11*cos(pi/4), 0.11*sin(pi/4); 0.30*cos(pi/4), 0.30*sin(pi/4)];
assert(max(abs(peaks(:) - expect(:))) < 1e-12, 'Toa do dinh notch sai');
assert(all(peaks(:, 1) > 0), 'peaks phai o nua mat phang fx > 0');
for k = 1:numel(P)
    assert(abs(P(k).fx*sz(2) - (P(k).col - floor(sz(2)/2) - 1)) <= 0.5, 'Chi so col sai');
end

%% 2. Mac dinh khi cfg rong trung mac dinh cua addNoise (0.11, 0.30, pi/4)
[~, pDef] = noisePeaks(struct(), sz);
assert(max(abs(pDef(:) - expect(:))) < 1e-12, 'Mac dinh noisePeaks khac addNoise');

%% 3. detect: do duoc dung cac dinh tu anh co nhieu tuan hoan (nen 0.5, khong co van)
I  = 0.5 * ones(sz);
In = addNoise(I, 'periodic', 0.2, 3);               % dung opts mac dinh cua addNoise
[Pd, pk] = noisePeaks(struct(), sz, 'detect', In, 4);
assert(numel(Pd) == 4, 'detect phai tim du 4 dinh');
assert(isequal(size(pk), [2 2]), 'detect phai ra 2 dinh notch');
tol = 1.5 / sz(1);
assert(max(abs(pk(:) - expect(:))) < tol, 'Dinh do duoc khong trung ly thuyet');

%% 4. detect tren anh khong co nhieu tuan hoan khong bao dinh gia
[~, none] = noisePeaks(struct(), sz, 'detect', addNoise(I, 'awgn', 0.05, 3), 4);
assert(isempty(none), 'Nhieu trang khong duoc cho ra dinh');

%% 5. Che do sai phai bao loi
ok = false; try, noisePeaks(cfg, sz, 'xyz'); catch, ok = true; end
assert(ok, 'mode sai phai bao loi');

fprintf('test_noisePeaks: PASS\n');
