clear; clc; close all;

[X, Y] = meshgrid(1:256, 1:256);
cx = 128; cy = 160;
R = sqrt((X - cx).^2 + (Y - cy).^2);
I_clean = 0.5 + 0.45 * cos(2 * pi * R / 9);

mask = (((X - 128) / 95).^2 + ((Y - 128) / 110).^2) <= 1;
I_clean(~mask) = 0;

theta_true = mod(atan2(Y - cy, X - cx), pi);
theta_true(~mask) = 0;

cfg.orient.blockSize = 16;
cfg.orient.smoothSigma = 8;
[theta_est, coh_est] = estOrient(I_clean, mask, cfg.orient);

assert(isequal(size(theta_est), size(I_clean)), 'FAIL: theta size mismatch');
assert(isequal(size(coh_est), size(I_clean)), 'FAIL: coh size mismatch');
assert(all(theta_est(:) >= 0 & theta_est(:) < pi), 'FAIL: theta out of [0, pi)');
assert(all(coh_est(:) >= 0 & coh_est(:) <= 1), 'FAIL: coh out of [0, 1]');
assert(all(theta_est(~mask) == 0) && all(coh_est(~mask) == 0), 'FAIL: outside mask not zeroed');

innerMask = (((X - 128) / 75).^2 + ((Y - 128) / 90).^2) <= 1;
evalRoi = innerMask & (R > 30);

diffAngle = abs(theta_est(evalRoi) - theta_true(evalRoi));
mae_deg = rad2deg(mean(min(diffAngle, pi - diffAngle)));
mean_coh = mean(coh_est(evalRoi));

mae_thresh = 3.0;
coh_thresh = 0.80;

fprintf('MAE angle: %.2f deg (threshold < %.1f deg)\n', mae_deg, mae_thresh);
fprintf('Mean Coherence: %.3f (threshold > %.2f)\n', mean_coh, coh_thresh);

if mae_deg < mae_thresh && mean_coh > coh_thresh
    fprintf('PASS\n');
else
    fprintf('FAIL\n');
    error('test_estOrient failed accuracy thresholds.');
end

figure('Name', 'test_estOrient - M1', 'Position', [100 100 850 380]);

subplot(1, 2, 1);
imshow(I_clean); hold on;
step = 16;
[cGrid, rGrid] = meshgrid(16:step:240, 16:step:240);
subMask = mask(16:step:240, 16:step:240);
ridgeAngle = theta_est(16:step:240, 16:step:240) + pi/2;
u = cos(ridgeAngle) * 6 .* subMask;
v = sin(ridgeAngle) * 6 .* subMask;
quiver(cGrid - u, rGrid - v, 2*u, 2*v, 0, 'r', 'LineWidth', 1.3);
title('Ridge Direction (\theta + \pi/2) inside ROI');

subplot(1, 2, 2);
imagesc(coh_est, [0 1]); axis image off; colorbar;
title('Coherence Map [0, 1]');
