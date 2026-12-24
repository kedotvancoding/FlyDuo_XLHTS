function I_enh = filterSTFT(I, mask, theta, freq, params)
% FILTERSTFT  Loc STFT theo khoi: moi khoi loc theo tan so va huong van rieng.
% Chu ky : I_enh = filterSTFT(I, mask, theta, freq, params)
% Dau vao: I      anh double [0,1]
%          mask   logical, true = vung van tay
%          theta  huong VUONG GOC van (rad, [0,pi))
%          freq   tan so van (chu ky/pixel)
%          params = cfg.filters.stft: W, stepFrac, n, bw, angBW, keep
% Dau ra : I_enh  anh double cung kich thuoc I, ngoai mask giu nguyen
% Nguoi phu trach: A7 (Nhat Linh)
%
% Cac buoc cho moi khoi W x W:
%   1) tru trung binh, nhan cua so Hann
%   2) FFT 2D co dem khong (2W x 2W) de tranh wrap-around
%   3) nhan H = keep + (1 - keep) * H_radial * H_angle
%   4) IFFT, cong lai trung binh, cong chong cac khoi

    W     = params.W;
    step  = max(1, round(W * params.stepFrac));
    n     = params.n;
    bw    = params.bw;
    angBW = params.angBW;
    keep  = params.keep;      % phan pho goc duoc giu lai (0 = chi lay dai thong)
    Nfft  = 2 * W;

    I    = double(I);
    mask = logical(mask);
    [M, N] = size(I);

    %% 1. Dem bien de pixel o mep cung duoc phu du cua so
    Ip = padarray(I,     [W W], 'symmetric');
    Mp = padarray(mask,  [W W], 'replicate');
    Tp = padarray(theta, [W W], 'replicate');
    Fp = padarray(freq,  [W W], 'replicate');
    [P, Q] = size(Ip);

    %% 2. Cua so Hann 2D va luoi tan so (chu ky/pixel)
    k   = (0:W-1)';
    w1  = 0.5 - 0.5*cos(2*pi*k/W);
    win = w1 * w1';

    f = (-Nfft/2 : Nfft/2-1) / Nfft;
    [FX, FY] = meshgrid(f, f);
    R   = sqrt(FX.^2 + FY.^2);
    R(R == 0) = eps;                 % tranh chia cho 0 tai DC
    PHI = atan2(FY, FX);

    %% 3. Loc tung khoi
    acc  = zeros(P, Q);              % tong cac khoi da loc
    wsum = zeros(P, Q);              % tong cua so

    for r = 1:step:(P - W + 1)
        for c = 1:step:(Q - W + 1)
            ri = r:r+W-1;
            ci = c:c+W-1;
            patch = Ip(ri, ci);
            mb    = Mp(ri, ci);
            out   = patch .* win;    % khoi nen: khong loc

            if any(mb(:))
                % huong khoi (lay trung binh goc kep) va tan so khoi (trung vi)
                t  = Tp(ri, ci);
                fb = Fp(ri, ci);
                th = 0.5 * atan2(sum(sin(2*t(mb))), sum(cos(2*t(mb))));
                f0 = median(fb(mb));

                % Butterworth thong dai quanh f0 (Bai 2.2)
                Hr = 1 ./ (1 + ((R.^2 - f0^2) ./ (R * bw)).^(2*n));

                % loc theo huong: d = goc lech giua tan so (u,v) va huong khoi
                d  = abs(mod(PHI - th + pi/2, pi) - pi/2);
                Ha = cos(pi/2 * min(d/angBW, 1)).^2;

                H = keep + (1 - keep) * Hr .* Ha;

                mu = sum(win(:) .* patch(:)) / sum(win(:));
                X  = fftshift(fft2((patch - mu) .* win, Nfft, Nfft));
                y  = real(ifft2(ifftshift(X .* H)));
                out = y(1:W, 1:W) + mu * win;
            end

            acc(ri, ci)  = acc(ri, ci)  + out;
            wsum(ri, ci) = wsum(ri, ci) + win;
        end
    end

    %% 4. Chia tong cua so va cat bo phan dem
    rr = W+1 : W+M;
    cc = W+1 : W+N;
    J  = acc(rr, cc) ./ max(wsum(rr, cc), eps);

    I_enh = I;
    I_enh(mask) = min(max(J(mask), 0), 1);
end
