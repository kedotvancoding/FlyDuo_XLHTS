function v = psnrMask(A, B, mask)
% PSNRMASK  PSNR (dB) trong mat na, anh thang [0,1].
if nargin < 3 || isempty(mask), mask = true(size(A)); end
d = double(A(mask)) - double(B(mask));
m = mean(d.^2);
if m == 0, v = Inf; else, v = 10 * log10(1 / m); end
end
