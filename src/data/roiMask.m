%% system
clc; clear; close all;
function [roi, thr] = roiMask(img, varargin)
%ROIMASK Mat na vung co van (ROI) cua anh van tay, dua tren do lech chuan theo khoi.
%
%   roi        = roiMask(img)
%   [roi, thr] = roiMask(img, 'Block',16, 'Method','otsu', 'ThrRatio',0.2, ...
%                             'Close',1, 'Open',1)
%
%   Dau vao
%     img      : ma tran 2D (hoac RGB, se lay trung binh 3 kenh), moi thang do.
%                Ket qua khong phu thuoc thang sang (nhan/cong hang so duong).
%   Ten-gia tri
%     'Block'    kich thuoc khoi (pixel), nguyen >= 2 va <= min(size(img)). Mac dinh 16.
%     'Method'   'otsu'  : nguong tu dong (Otsu) tren do lech chuan cac khoi (mac dinh)
%                'ratio' : khoi co std > ThrRatio*max(std) la van
%     'ThrRatio' dung cho 'ratio', trong (0,1). Mac dinh 0.2.
%     'Close'    muc dong hinh thai (tinh theo khoi, 0 = tat). Mac dinh 1.
%     'Open'     muc mo hinh thai (tinh theo khoi, 0 = tat). Mac dinh 1.
%
%   Dau ra
%     roi : logical, cung kich thuoc anh. Chi gom MOT vung lien thong (8-lang gieng)
%           lon nhat; da lap lo. Anh phang (khong co van) cho roi toan false.
%     thr : nguong do lech chuan da dung (0 neu anh phang).
%
%   Anh co kich thuoc khong chia het cho Block duoc dem phan xa o mep roi cat lai.
%   Can Image Processing Toolbox (strel, imclose, imopen, imfill, bwconncomp).
%
%   Xem them: prepImage

p = inputParser;
p.FunctionName = 'roiMask';
addParameter(p, 'Block', 16, @(v) isnumeric(v) && isscalar(v) && v >= 2 && v == round(v));
addParameter(p, 'Method', 'otsu', @(s) ischar(s) || (isstring(s) && isscalar(s)));
addParameter(p, 'ThrRatio', 0.2, @(v) isnumeric(v) && isscalar(v) && v > 0 && v < 1);
addParameter(p, 'Close', 1, @(v) isnumeric(v) && isscalar(v) && v >= 0 && v == round(v));
addParameter(p, 'Open', 1, @(v) isnumeric(v) && isscalar(v) && v >= 0 && v == round(v));
parse(p, varargin{:});
o = p.Results;
method = lower(char(o.Method));
if ~any(strcmp(method, {'otsu', 'ratio'}))
    error('roiMask:badMethod', 'Method phai la ''otsu'' hoac ''ratio'' (nhan duoc ''%s'').', method);
end

x = grayDouble(img);
[h, w] = size(x);
block = o.Block;
if block > min(h, w)
    error('roiMask:blockTooLarge', 'Block = %d lon hon kich thuoc anh (%d x %d).', block, h, w);
end

% Dem phan xa o mep (post) cho vua khoi
ph = mod(-h, block);
pw = mod(-w, block);
P = x([1:h, h:-1:h-ph+1], [1:w, w:-1:w-pw+1]);
nbr = size(P, 1) / block;
nbc = size(P, 2) / block;

% Do lech chuan tung khoi (chia N, cung quy uoc voi std(.,1))
S = zeros(nbr, nbc);
for i = 1:nbr
    for j = 1:nbc
        blk = P((i-1)*block+1 : i*block, (j-1)*block+1 : j*block);
        S(i, j) = std(blk(:), 1);
    end
end

if max(S(:)) < 1e-9
    % Anh phang: khong co van
    mb = false(nbr, nbc);
    thr = 0;
else
    if strcmp(method, 'otsu')
        thr = otsuThreshold(S(:));
    else
        thr = o.ThrRatio * max(S(:));
    end
    mb = S > thr;

    % Lam sach o muc khoi: dong, mo, lap lo
    if o.Close > 0
        mb = imclose(mb, strel('square', 2*o.Close + 1));
    end
    if o.Open > 0
        mb = imopen(mb, strel('square', 2*o.Open + 1));
    end
    mb = imfill(mb, 'holes');

    % Giu vung lien thong lon nhat
    cc = bwconncomp(mb, 8);
    if cc.NumObjects > 1
        [~, k] = max(cellfun(@numel, cc.PixelIdxList));
        mb = false(size(mb));
        mb(cc.PixelIdxList{k}) = true;
    end
end

% Phong to tu luoi khoi ve luoi pixel, cat phan dem
roi = kron(double(mb), ones(block)) > 0;
roi = roi(1:h, 1:w);
end

% ---------------------------------------------------------------
function x = grayDouble(img)
validateattributes(img, {'numeric', 'logical'}, {'nonempty', 'real', 'nonnan', 'finite'}, ...
    'roiMask', 'img');
if ~(ndims(img) == 2 || (ndims(img) == 3 && size(img, 3) >= 3))
    error('roiMask:badInput', 'img phai la ma tran 2D hoac anh RGB (M x N x 3).');
end
x = double(img);
if ndims(x) == 3
    x = mean(x(:, :, 1:3), 3);
end
end

% ---------------------------------------------------------------
function thr = otsuThreshold(v)
%OTSUTHRESHOLD Nguong Otsu cho vector gia tri (64 bin).
nbins = 64;
[counts, edges] = histcounts(v, nbins);
centers = (edges(1:end-1) + edges(2:end)) / 2;
counts = counts(:)';
w0 = cumsum(counts);
w1 = w0(end) - w0;
m0 = cumsum(counts .* centers);
mt = m0(end);
mu0 = m0 ./ w0;
mu1 = (mt - m0) ./ w1;
between = w0 .* w1 .* (mu0 - mu1).^2;
between(~isfinite(between)) = 0;
[~, k] = max(between);
thr = centers(k);
end
