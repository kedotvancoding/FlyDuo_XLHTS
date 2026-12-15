function [I, mask, theta, freq] = makeSwirl(N)
% MAKESWIRL  Anh van xoay tong hop co dap an dung (theta, f oracle).
%   Nguoi phu trach: A6 (Gabor)
%   [I, mask, theta, freq] = makeSwirl(N)   N = canh anh (mac dinh 256)
%   I = 0.5 + 0.5 cos(phi), phi = 2 pi (f0 r + a r^2) + 3 atan2(dy, dx)
%   theta = phuong gradient cua phi (vuong goc van, CONVENTIONS muc 2), mod pi
%   freq  = |grad phi| / (2 pi)    mask: 18 < r < 110 (khi N = 256)
if nargin < 1, N = 256; end
f0 = 0.0476;  a = 5.6e-4;
c  = (N + 1) / 2;
[X, Y] = meshgrid(1:N, 1:N);
dx = X - c;  dy = Y - c;
r  = max(sqrt(dx.^2 + dy.^2), 1e-6);
phi = 2*pi*(f0*r + a*r.^2) + 3*atan2(dy, dx);
I = 0.5 + 0.5*cos(phi);
dphir = 2*pi*(f0 + 2*a*r);
gx = dphir .* dx ./ r - 3 * dy ./ r.^2;
gy = dphir .* dy ./ r + 3 * dx ./ r.^2;
theta = mod(atan2(gy, gx), pi);
freq  = sqrt(gx.^2 + gy.^2) / (2*pi);
mask  = (r > 18 * N/256) & (r < 110 * N/256);
end
