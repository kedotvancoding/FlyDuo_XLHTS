% TEST_BUTTER  Kiem tra filterButter (loc thong thap Butterworth mien tan so).
clc; clear; close all;

root = fileparts(fileparts(mfilename('fullpath')));   % file dat trong tests/
addpath(genpath(fullfile(root, 'src')));

[x, ~] = meshgrid(0:255, 0:255);
low  = 0.5 + 0.4*sin(2*pi*0.02*x);      % song sin tan so thap
high = 0.5 + 0.4*sin(2*pi*0.40*x);      % song sin tan so cao
r = 65:192;                             % vung giua, tranh hieu ung vien

%% Test 1: moi bac, dau ra cung kich thuoc va khong co NaN
for n = [2 4 6 8]
    p = struct('fc', 0.15, 'n', n);
    out = filterButter(low, [], [], [], p);
    assert(isequal(size(out), size(low)), 'Sai kich thuoc voi n = %d', n);
    assert(all(isfinite(out(:))), 'Co NaN/Inf voi n = %d', n);
end
disp('[Test 1] OK');

%% Test 2: giu tan so thap, loai tan so cao
p = struct('fc', 0.15, 'n', 4);
outLow  = filterButter(low,  [], [], [], p);
outHigh = filterButter(high, [], [], [], p);
a = outLow(r, r);   b = low(r, r);
c = outHigh(r, r);  d = high(r, r);
ratioLow  = std(a(:)) / std(b(:));
ratioHigh = std(c(:)) / std(d(:));
fprintf('[Test 2] giu lai: thap %.3f (~1), cao %.4f (~0)\n', ratioLow, ratioHigh);
assert(ratioLow  > 0.9,  'Tan so thap bi mat qua nhieu');
assert(ratioHigh < 0.05, 'Tan so cao khong bi loai');
disp('[Test 2] OK');

%% Test 3: fc sai phai bao loi
baoLoi = false;
try
    filterButter(low, [], [], [], struct('fc', 0.7, 'n', 4));
catch
    baoLoi = true;
end
assert(baoLoi, 'Khong bao loi khi fc = 0.7');
disp('[Test 3] OK');

%% Hinh: bac 2 va bac 8 (quan sat ringing)
I = low/2 + high/2;
figure;
subplot(1,3,1); imshow(I); title('goc');
subplot(1,3,2); imshow(filterButter(I, [], [], [], struct('fc', 0.15, 'n', 2))); title('n = 2');
subplot(1,3,3); imshow(filterButter(I, [], [], [], struct('fc', 0.15, 'n', 8))); title('n = 8');
