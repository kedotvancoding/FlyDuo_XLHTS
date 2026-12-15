% TEST_SPECTRUM2D  Kiem thu spectrum2D: la ham hop le, kich thuoc, truc tan so, dinh pho.
% In PASS hoac bao loi. Nguoi phu trach: A3 (Minh Duc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));

%% 1. Phai la ham (neu la script, nargin se bao loi)
assert(nargin('spectrum2D') ~= 0, 'spectrum2D phai la ham');

%% 2. Song sin: dinh dung (fx, fy) = (+-1/8, 0), pho doi xung
N = 128;  f0 = 1/8;
[X, ~] = meshgrid(0:N-1, 0:N-1);
I = 0.5 + 0.3 * sin(2*pi*f0*X);
[S, fx, fy] = spectrum2D(I, false);                  % chu ky chung spectrum2D(I, doPlot)
assert(isequal(size(S), [N N]) && numel(fx) == N && numel(fy) == N);
assert(abs(fx(1) + 0.5) < 1e-12 && all(diff(fx) > 0), 'Truc fx sai');
[~, k] = max(S(:));
[r, c] = ind2sub(size(S), k);
assert(abs(abs(fx(c)) - f0) < 1e-12, 'Sai fx cua dinh');
assert(abs(fy(r)) < 1e-12, 'Sai fy cua dinh');
assert(abs(S(r, c) - S(N + 2 - r, N + 2 - c)) < 1e-6, 'Pho khong doi xung');

%% 3. Dang name-value, anh chu nhat, khong ve khi Plot=false
nf = numel(findall(0, 'Type', 'figure'));
S2 = spectrum2D(rand(64, 96), 'Plot', false, 'Window', false);
assert(isequal(size(S2), [64 96]));
S3 = spectrum2D(uint8(255 * rand(32)), false);       % nhan ca anh uint8
assert(isequal(size(S3), [32 32]));
assert(numel(findall(0, 'Type', 'figure')) == nf, 'Plot=false van mo hinh');

%% 4. Thanh phan DC bi loai: anh phang cho pho ~ 0
S4 = spectrum2D(0.7 * ones(32), false);
assert(max(S4(:)) < 1e-9, 'Anh phang phai co pho ~ 0');

%% 5. Dau vao sai phai bao loi
ok = false; try, spectrum2D('abc', false); catch, ok = true; end
assert(ok, 'Dau vao khong phai so phai bao loi');
ok = false; try, spectrum2D(rand(8), 'Foo', 1); catch, ok = true; end
assert(ok, 'Ten tham so la phai bao loi');

fprintf('test_spectrum2D: PASS\n');
