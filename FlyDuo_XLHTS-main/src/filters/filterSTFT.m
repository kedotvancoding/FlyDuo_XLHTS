function I_enh = filterSTFT(I, mask, theta, freq, params)
% FILTERSTFT  Loc mien tan so theo khoi chong lan (STFT), BAN TAM do A1 dung de tich hop M2.
%   I_enh = filterSTFT(I, mask, theta, freq, params)
%
%   I      : anh double [0,1]        mask : logical, cung kich thuoc
%   theta  : huong (rad, [0,pi)), vuong goc van   freq : chu ky/pixel
%   params : cfg.filters.stft = struct('W','stepFrac','n','bw','angBW')
%            W = canh khoi, stepFrac = buoc nhay / W, n = bac Butterworth,
%            bw = do rong dai (chu ky/pixel), angBW = do rong goc (rad)
%   I_enh  : double, cung kich thuoc I.
%
%   Moi khoi: nhan cua so Hann -> FFT2 -> nhan H = H_radial * H_angle -> IFFT2
%   -> cong chong lan, chia cho tong cua so.
%   Nguoi phu trach chinh: A7 (Nhat Linh). A7 thay file nay bang ban chinh thuc.

W    = params.W;
step = max(1, round(W * params.stepFrac));
n    = params.n;
bw   = params.bw;
angBW = params.angBW;

[M, N] = size(I);
% dem 0 them W de khoi cuoi khong bi cat (tranh wrap-around)
Ip = zeros(M + 2*W, N + 2*W);
Ip(W+1:W+M, W+1:W+N) = I - 0.5;      % tru nen xam, bo thanh phan DC
[P, Q] = size(Ip);

% cua so Hann 2D
w1 = 0.5 * (1 - cos(2*pi*(0:W-1)'/(W-1)));
win = w1 * w1';

% luoi tan so cua khoi (chu ky/pixel)
fr = ((0:W-1) - floor(W/2)) / W;
[FX, FY] = meshgrid(fr, fr);
R   = sqrt(FX.^2 + FY.^2);
PHI = atan2(FY, FX);

out  = zeros(P, Q);
wsum = zeros(P, Q);

for r = 1:step:(P - W + 1)
    for c = 1:step:(Q - W + 1)
        blk = Ip(r:r+W-1, c:c+W-1) .* win;

        % huong va tan so cua khoi: lay o tam khoi (toa do anh goc)
        rc = min(max(r + floor(W/2) - W, 1), M);
        cc = min(max(c + floor(W/2) - W, 1), N);
        th = theta(rc, cc);
        f0 = freq(rc, cc);

        % H_radial: Butterworth thong dai quanh f0
        Hr = 1 ./ (1 + ((R - f0) ./ (bw/2)).^(2*n));

        % H_angle: gradient vuong goc van nen pho tap trung o goc th (va th + pi)
        d  = abs(mod(PHI - th + pi/2, pi) - pi/2);
        Ha = 1 ./ (1 + (d ./ (angBW/2)).^(2*n));

        B = real(ifft2(ifftshift(fftshift(fft2(blk)) .* (Hr .* Ha))));

        out(r:r+W-1, c:c+W-1)  = out(r:r+W-1, c:c+W-1) + B .* win;
        wsum(r:r+W-1, c:c+W-1) = wsum(r:r+W-1, c:c+W-1) + win .* win;
    end
end

G = out ./ max(wsum, 1e-3);
G = G(W+1:W+M, W+1:W+N);

% bo loc co the ha bien do: dua ve cung do lech chuan trong ROI roi cong lai nen xam
if any(mask(:)) && std(G(mask)) > 0
    G = G * (std(I(mask)) / std(G(mask)));
end
I_enh = 0.5 + G;
I_enh(~mask) = I(~mask);     % ngoai ROI giu nguyen
I_enh(~isfinite(I_enh)) = I(~isfinite(I_enh));
end
