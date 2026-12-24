% TEST_FILTERSTFT  Kiem tra nhanh filterSTFT bang anh song sin (van gia).
clc; clear; close all;

root = fileparts(fileparts(mfilename('fullpath')));   % file dat trong tests/
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
cfg = config();

[x, y] = meshgrid(0:127, 0:127);
f0 = 1/9;  th = pi/6;
clean = 0.5 + 0.3*cos(2*pi*f0*(x*cos(th) + y*sin(th)));
rng(1);
noisy = min(max(clean + 0.2*randn(size(clean)), 0), 1);

mask  = true(size(clean));
theta = th * ones(size(clean));
freq  = f0 * ones(size(clean));

out = filterSTFT(noisy, mask, theta, freq, cfg.filters.stft);

mseIn  = mean((noisy(:) - clean(:)).^2);
mseOut = mean((out(:)   - clean(:)).^2);
fprintf('MSE truoc loc: %.4f | sau loc: %.4f\n', mseIn, mseOut);

assert(isequal(size(out), size(clean)), 'Sai kich thuoc');
assert(all(isfinite(out(:))), 'Co NaN/Inf');
assert(mseOut < mseIn/2, 'Loc chua giam duoc nhieu');
disp('filterSTFT: OK');

figure;
subplot(1,3,1); imshow(clean); title('sach');
subplot(1,3,2); imshow(noisy); title('nhieu');
subplot(1,3,3); imshow(out);   title('sau STFT');
