% TEST_ADDNOISE  Kiem thu addNoise cho ca 7 loai nhieu (anh tong hop, khong can du lieu).
% In PASS hoac bao loi. Chay duoc tu bat ky thu muc nao. Nguoi phu trach: A3 (Minh Duc)
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));

[X, Y] = meshgrid(1:256);
clean = 0.5 + 0.3 * sin(2*pi*(1/9)*(X*cos(pi/6) + Y*sin(pi/6)));   % van song sin xoay
mid   = 0.5 * ones(256);                                            % nen phang de do thong ke
types = {'awgn', 'saltpepper', 'speckle', 'blur', 'background', 'periodic', 'dry'};

%% 1. Dinh dang dau ra: double, cung kich thuoc, trong [0,1]
for t = 1:numel(types)
    out = addNoise(clean, types{t}, 0.1, 1);
    assert(isa(out, 'double') && isequal(size(out), size(clean)), 'Sai dinh dang: %s', types{t});
    assert(all(out(:) >= 0 & out(:) <= 1), 'Ngoai [0,1]: %s', types{t});
end

%% 2. Tai lap theo seed; khac seed thi khac (tru blur la tat dinh)
for t = 1:numel(types)
    if strcmp(types{t}, 'blur'), continue; end
    a = addNoise(clean, types{t}, 0.1, 7);
    b = addNoise(clean, types{t}, 0.1, 7);
    c = addNoise(clean, types{t}, 0.1, 8);
    assert(isequal(a, b), 'Cung seed phai cung ket qua: %s', types{t});
    assert(~isequal(a, c), 'Khac seed phai khac ket qua: %s', types{t});
end
assert(isequal(addNoise(clean, 'blur', 2, 1), addNoise(clean, 'blur', 2, 99)), 'blur phai tat dinh');

%% 3. AWGN: std(n) = sigma, trung binh ~ 0
sigma = 0.05;
n = addNoise(mid, 'awgn', sigma, 1) - mid;
assert(abs(std(n(:)) - sigma) < 0.05*sigma, 'AWGN sai sigma');
assert(abs(mean(n(:))) < 0.002, 'AWGN lech trung binh');

%% 4. Speckle: n = (In - I)./I co phuong sai = level
v = 0.04;
n = (addNoise(mid, 'speckle', v, 1) - mid) ./ mid;
assert(abs(var(n(:)) - v) < 0.1*v, 'Speckle sai phuong sai');

%% 5. Salt & pepper: chi 0/1 o pixel bi thay, ti le ~ d, muoi = tieu
d  = 0.10;
sp = addNoise(mid, 'saltpepper', d, 1);
hit = (sp ~= mid);
assert(all(sp(hit) == 0 | sp(hit) == 1));
assert(abs(mean(hit(:)) - d) < 0.005, 'Mat do S&P sai');
assert(abs(mean(sp(hit)) - 0.5) < 0.03, 'Muoi/tieu khong can bang');

%% 6. Blur: giam do bien thien; contrast nho hon thi nhat hon
b1 = addNoise(clean, 'blur', 2, 1, struct('contrast', 1));
b2 = addNoise(clean, 'blur', 2, 1, struct('contrast', 0.5));
assert(var(b1(:)) < var(clean(:)), 'Blur phai giam do bien thien');
assert(var(b2(:)) < var(b1(:)),    'contrast nho phai lam anh nhat hon');

%% 7. Background: dinh-dinh <= level va nang luong chu yeu o tan so thap
lv = 0.4;
dd = addNoise(mid, 'background', lv, 1) - mid;
assert(max(dd(:)) - min(dd(:)) <= lv + 1e-9, 'Bien do nen vuot level');
assert(max(dd(:)) - min(dd(:)) >= 0.5*lv,    'Bien do nen qua nho');
F = abs(fftshift(fft2(dd - mean(dd(:))))).^2;
f = ((0:255) - 128) / 256;
[FX, FY] = meshgrid(f, f);
assert(sum(F(hypot(FX, FY) > 0.1)) / sum(F(:)) < 0.01, 'Nen khong deu phai la tan so thap');

%% 8. Periodic: cong suat nhieu = level^2 (hai song sin, moi song a^2/2)
a = 0.1;
dd = addNoise(mid, 'periodic', a, 1) - mid;
assert(abs(mean(dd(:).^2) - a^2) < 0.1*a^2, 'Cong suat nhieu tuan hoan sai');

%% 9. Dry: ti le pixel bi thay ~ level
lv = 0.2;
od = addNoise(clean, 'dry', lv, 1);
assert(abs(mean(abs(od(:) - clean(:)) > 1e-12) - lv) < 0.005, 'Ti le mat na dry sai');
assert(isequal(addNoise(clean, 'dry', 0, 1), clean), 'dry level 0 phai giu nguyen anh');

%% 10. Khong lam hong anh goc va trang thai RNG cua noi goi
c0 = clean;  rng(123);  r1 = rand;
rng(123);  addNoise(clean, 'awgn', 0.05, 5);  r2 = rand;
assert(isequal(c0, clean) && r1 == r2, 'RNG hoac anh goc bi thay doi');

%% 11. Loai nhieu sai va muc sai phai bao loi
ok = false; try, addNoise(clean, 'abc', 0.1, 1); catch, ok = true; end
assert(ok, 'Loai nhieu sai phai bao loi');
ok = false; try, addNoise(clean, 'saltpepper', 1.5, 1); catch, ok = true; end
assert(ok, 'Ti le S&P > 1 phai bao loi');

fprintf('test_addNoise: PASS\n');
