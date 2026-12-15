
clear; clc; close all;

% Anh thu: anh co san cua Matlab. Muon dung anh cua ban thi bo comment dong duoi.
I = im2double(imread('cameraman.tif'));
% I = im2double(imread('D:\duong_dan\anh_cua_ban.png'));
if size(I,3) == 3, I = rgb2gray(I); end
[M, N] = size(I);

%% Test 1: voi moi bac, dau ra cung kich thuoc dau vao
for n = [2 4 6 8]
    out = butterLP(I, 0.15, n);
    assert(isequal(size(out), [M N]), 'Sai kich thuoc voi n = %d', n);
    fprintf('[Test 1] n = %d: kich thuoc %d x %d  -> OK\n', n, size(out,1), size(out,2));
end

%% Test 2: low-pass giu tan so thap, loai tan so cao (do trong vung giua anh)
[x, ~] = meshgrid(0:N-1, 0:M-1);
low  = 0.5 + 0.4*sin(2*pi*0.02*x);      % song sin tan so thap  (0.02 chu ky/pixel)
high = 0.5 + 0.4*sin(2*pi*0.40*x);      % song sin tan so cao   (0.40 chu ky/pixel)
r = round(M/4):round(3*M/4);            % vung giua, tranh hieu ung vien
c = round(N/4):round(3*N/4);

outLow  = butterLP(low,  0.15, 4);
outHigh = butterLP(high, 0.15, 4);
ratioLow  = std(outLow(r, c),  0, 'all') / std(low(r, c),  0, 'all');
ratioHigh = std(outHigh(r, c), 0, 'all') / std(high(r, c), 0, 'all');
fprintf('[Test 2] giu lai tan so thap : %.3f (ky vong ~1)\n', ratioLow);
fprintf('[Test 2] giu lai tan so cao  : %.4f (ky vong ~0)\n', ratioHigh);
assert(ratioLow  > 0.9,  'Tan so thap bi mat qua nhieu');
assert(ratioHigh < 0.05, 'Tan so cao khong bi loai');
disp('[Test 2] OK');

%% Test 3: tham so sai phai bao loi
try
    butterLP(I, 0.7, 4);                % fc > 0.5 la khong hop le
    error('Khong bao loi khi fc = 0.7');
catch ME
    if contains(ME.message, 'fc phai')
        disp('[Test 3] fc khong hop le -> bao loi dung  OK');
    else
        rethrow(ME);
    end
end

%% Hinh: bac 2/4/6/8 va co / khong zero-padding
figure('Name', 'Test butterLP');
subplot(2,4,1); imshow(I); title('Goc');
for k = 1:4
    n = 2*k;
    subplot(2,4,1+k); imshow(butterLP(I, 0.15, n), []); title(sprintf('n = %d', n));
end
withPad    = butterLP(I, 0.15, 4, true);
withoutPad = butterLP(I, 0.15, 4, false);
subplot(2,4,6); imshow(withPad, []);    title('Co zero-pad');
subplot(2,4,7); imshow(withoutPad, []); title('Khong pad');
subplot(2,4,8); imshow(abs(withPad - withoutPad), []); title('|sai khac| o vien');

disp('Xong. Neu khong co loi do nao thi butterLP chay on.');
