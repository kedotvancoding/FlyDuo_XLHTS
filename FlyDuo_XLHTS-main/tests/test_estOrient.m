% TEST_ESTORIENT Unit test for estOrient (CONVENTIONS sec 2, 3, 6).
% Owner: A4 (Thanh Cuong)

clear; clc;

thisDir = fileparts(mfilename('fullpath'));
rootDir = fileparts(thisDir);
addpath(genpath(fullfile(rootDir, 'src')));
addpath(fullfile(rootDir, 'config'));

cfg = config('M2');
cfg.orient.smoothSigma = 8;

[X, Y] = meshgrid(1:256, 1:256);
cx = 128; cy = 160;
R = sqrt((X - cx).^2 + (Y - cy).^2);
I_clean = 0.5 + 0.45 * cos(2 * pi * R / 9);

mask = (((X - 128) / 95).^2 + ((Y - 128) / 110).^2) <= 1;
I_clean(~mask) = 0;

theta_true = mod(atan2(Y - cy, X - cx), pi);
theta_true(~mask) = 0;

[theta_est, coh_est] = estOrient(I_clean, mask, cfg.orient);

assert(isa(theta_est, 'double') && isequal(size(theta_est), size(I_clean)), 'FAIL: bad theta type/size');
assert(isa(coh_est, 'double') && isequal(size(coh_est), size(I_clean)), 'FAIL: bad coh type/size');
assert(all(isfinite(theta_est(:))) && all(theta_est(:) >= 0 & theta_est(:) < pi), 'FAIL: theta out of [0, pi)');
assert(all(isfinite(coh_est(:))) && all(coh_est(:) >= 0 & coh_est(:) <= 1), 'FAIL: coh out of [0, 1]');
assert(all(theta_est(~mask) == 0) && all(coh_est(~mask) == 0), 'FAIL: outside mask not zeroed');

innerMask = (((X - 128) / 75).^2 + ((Y - 128) / 90).^2) <= 1;
evalRoi = innerMask & (R > 30);

diffAngle = abs(mod(theta_est(evalRoi) - theta_true(evalRoi) + pi/2, pi) - pi/2);
mae_deg = rad2deg(mean(diffAngle));
mean_coh = mean(coh_est(evalRoi));

assert(mae_deg < 3.0, sprintf('FAIL: MAE %.2f deg >= 3.0 deg', mae_deg));
assert(mean_coh > 0.80, sprintf('FAIL: mean coherence %.3f <= 0.80', mean_coh));

fprintf('test_estOrient: MAE = %.2f deg, Coherence = %.3f -> PASS\n', mae_deg, mean_coh);
