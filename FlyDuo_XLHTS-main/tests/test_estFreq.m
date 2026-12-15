% TEST_ESTFREQ Unit test for estFreq (CONVENTIONS sec 1, 2, 3, 6).
% Owner: A4 (Thanh Cuong)

clear; clc;

thisDir = fileparts(mfilename('fullpath'));
rootDir = fileparts(thisDir);
addpath(genpath(fullfile(rootDir, 'src')));
addpath(fullfile(rootDir, 'config'));

cfg = config('M2');

[X, Y] = meshgrid(1:256, 1:256);
theta_true = deg2rad(35);
freq_true  = 1 / 8.5;

% Model from CONVENTIONS sec 2: I(x,y) = A*cos(2*pi*f*(x*cos(theta) + y*sin(theta)))
xp = X * cos(theta_true) + Y * sin(theta_true);
I_clean = 0.5 + 0.45 * cos(2 * pi * freq_true * xp);

mask = (((X - 128) / 95).^2 + ((Y - 128) / 110).^2) <= 1;
I_clean(~mask) = 0;
theta_map = theta_true * ones(size(I_clean));
theta_map(~mask) = 0;

freq_est = estFreq(I_clean, mask, theta_map, cfg.freq);

assert(isa(freq_est, 'double') && isequal(size(freq_est), size(I_clean)), 'FAIL: bad freq type/size');
assert(all(isfinite(freq_est(:))), 'FAIL: freq contains NaN or Inf');
assert(all(freq_est(:) >= cfg.freq.range(1) & freq_est(:) <= cfg.freq.range(2)), 'FAIL: freq out of cfg.freq.range');

innerMask = (((X - 128) / 70).^2 + ((Y - 128) / 85).^2) <= 1;
mae_freq = mean(abs(freq_est(innerMask) - freq_true));

assert(mae_freq < 0.008, sprintf('FAIL: MAE freq %.5f >= 0.008 cycles/px', mae_freq));

fprintf('test_estFreq: true = %.4f, est = %.4f, MAE = %.5f cycles/px -> PASS\n', ...
    freq_true, mean(freq_est(innerMask)), mae_freq);
