%% system
clc; clear; close all;
function [normImg, roi, info] = prepImage(img, varargin)
%PREPIMAGE Chuan hoa + tao mat na ROI cho anh van tay (buoc 2 cua quy trinh).
%
%   [normImg, roi]       = prepImage(img)
%   [normImg, roi, info] = prepImage(img, 'Block',16, 'Method','otsu', ...
%                                    'ThrRatio',0.2, 'TargetMean',0.5, 'TargetStd',0.2)
%
%   Dau vao
%     img : anh xam 2D (hoac RGB). Cac kieu duoc nhan:
%             uint8   -> chia 255        uint16 -> chia 65535
%             logical -> 0/1             double/single/int khac -> neu max > 1.5
%                                        thi coi la thang 0-255 va chia 255.
%           (Anh double 0-255 rat toi, max <= 1.5, se bi hieu nham la thang 0-1.)
%   Ten-gia tri
%     'Block','Method','ThrRatio' : truyen cho roiMask (xem help roiMask)
%     'TargetMean' trung binh muc tieu trong ROI, trong (0,1). Mac dinh 0.5.
%     'TargetStd'  do lech chuan muc tieu trong ROI, > 0.     Mac dinh 0.2.
%
%   Dau ra
%     normImg : double, thang [0,1]. (x - mu)/sd*TargetStd + TargetMean, voi mu, sd
%               tinh TRONG ROI (nen nen trang khong keo lech), roi kep ve [0,1].
%     roi     : logical, cung kich thuoc anh (tu roiMask).
%     info    : struct gom roiRatio, stdThreshold, meanInROI, stdInROI
%               (meanInROI, stdInROI la thong ke cua anh sau khi ve thang [0,1],
%               truoc chuan hoa).
%
%   Anh phang (khong co van): roi toan false, normImg = TargetMean.
%
%   Xem them: roiMask

p = inputParser;
p.FunctionName = 'prepImage';
addParameter(p, 'Block', 16, @(v) isnumeric(v) && isscalar(v) && v >= 2 && v == round(v));
addParameter(p, 'Method', 'otsu', @(s) ischar(s) || (isstring(s) && isscalar(s)));
addParameter(p, 'ThrRatio', 0.2, @(v) isnumeric(v) && isscalar(v) && v > 0 && v < 1);
addParameter(p, 'TargetMean', 0.5, @(v) isnumeric(v) && isscalar(v) && v > 0 && v < 1);
addParameter(p, 'TargetStd', 0.2, @(v) isnumeric(v) && isscalar(v) && v > 0);
parse(p, varargin{:});
o = p.Results;

x = toUnit(img);
[roi, thr] = roiMask(x, 'Block', o.Block, 'Method', o.Method, 'ThrRatio', o.ThrRatio);
[normImg, mu, sd] = normalizeROI(x, roi, o.TargetMean, o.TargetStd);

info = struct('roiRatio', mean(roi(:)), 'stdThreshold', thr, ...
              'meanInROI', mu, 'stdInROI', sd);
end

% ---------------------------------------------------------------
function x = toUnit(img)
validateattributes(img, {'numeric', 'logical'}, {'nonempty', 'real', 'nonnan', 'finite'}, ...
    'prepImage', 'img');
if ~(ndims(img) == 2 || (ndims(img) == 3 && size(img, 3) >= 3))
    error('prepImage:badInput', 'img phai la ma tran 2D hoac anh RGB (M x N x 3).');
end
if isa(img, 'uint8')
    x = double(img) / 255;
elseif isa(img, 'uint16')
    x = double(img) / 65535;
else
    x = double(img);
    if max(x(:)) > 1.5
        x = x / 255;
    end
end
if ndims(x) == 3
    x = mean(x(:, :, 1:3), 3);
end
x = min(max(x, 0), 1);
end

% ---------------------------------------------------------------
function [out, mu, sd] = normalizeROI(x, roi, tMean, tStd)
if any(roi(:))
    vals = x(roi);
else
    vals = x(:);
end
mu = mean(vals);
sd = std(vals, 1);
if sd < 1e-6
    sd = 1;
end
out = (x - mu) / sd * tStd + tMean;
out = min(max(out, 0), 1);
end
