function theta = estOrientSobel(I, sigmaPre, sigmaTensor)
% ESTORIENTSOBEL  Uoc luong huong (huong gradient, vuong goc van) bang tensor Sobel.
%   Nguoi phu trach: A6 (Gabor)
%   Bo uoc luong don gian de thi nghiem; KHONG phai estOrient cua A4.
%   theta = 0.5*atan2(2 Gxy, Gxx - Gyy) -> mod pi (CONVENTIONS muc 2).
if nargin < 2, sigmaPre = 1.5; end
if nargin < 3, sigmaTensor = 8; end
Is = imgaussfilt(double(I), sigmaPre);
sx = [-1 0 1; -2 0 2; -1 0 1] / 8;
Gx = imfilter(Is, sx,  'symmetric', 'corr');
Gy = imfilter(Is, sx', 'symmetric', 'corr');
Gxx = imgaussfilt(Gx.^2,  sigmaTensor);
Gyy = imgaussfilt(Gy.^2,  sigmaTensor);
Gxy = imgaussfilt(Gx.*Gy, sigmaTensor);
theta = mod(0.5 * atan2(2*Gxy, Gxx - Gyy), pi);
end
