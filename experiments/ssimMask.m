function v = ssimMask(A, B, mask)
% SSIMMASK  SSIM trung binh trong mat na (can Image Processing Toolbox).
if nargin < 3 || isempty(mask), mask = true(size(A)); end
[~, S] = ssim(double(A), double(B), 'DynamicRange', 1);
v = mean(S(mask));
end
