function I_enh = filterSTFT(I, mask, theta, freq, params)
% FILTERSTFT  Lọc STFT thích nghi theo hướng và tần số vân (khối chồng lấp, H = H_radial · H_angle).
%   I_enh = filterSTFT(I, mask, theta, freq, params)
%
%   Đầu vào:
%     I       double, H×W, ảnh xám 1 kênh, thang [0,1]
%     mask    logical, H×W, true = vùng có vân (ROI). Khối có tâm nằm ngoài ROI được giữ nguyên.
%     theta   double, H×W, radian [0,π), hướng vân (hướng gradient, CONVENTIONS mục 2)
%     freq    double, H×W, chu kỳ/pixel, tần số vân
%     params  = cfg.filters.stft, gồm:
%               .W         cạnh khối (pixel), nguyên >= 8 (vd 16, 32, 48)
%               .stepFrac  bước nhảy = round(W*stepFrac), 0 < stepFrac <= 0.5 (vd 0.25, 0.5)
%               .n         bậc Butterworth thông dải theo bán kính (2..6)
%               .bw        độ rộng dải theo bán kính, chu kỳ/pixel
%               .angBW     nửa độ rộng góc, radian, 0 < angBW <= pi/2
%   Đầu ra:
%     I_enh   double, H×W, cùng kích thước I (run_all tự cắt về [0,1])
%
%   Mỗi khối W×W: nhân cửa sổ Hann -> FFT 2D (kích thước W, nên Δf = 1/W) -> nhân H -> IFFT.
%   H = H_radial · H_angle:
%     H_radial = 1/(1 + ((r²-f0²)/(r·bw))^(2n))        Butterworth thông dải quanh f0 = tần số vân của khối
%     H_angle  = cos²(π/2 · d/angBW) nếu d < angBW      d = lệch góc giữa hướng tần số và theta của khối
%   Trung bình cục bộ (thành phần DC) được giữ lại; các khối cộng chồng rồi chia cho tổng cửa sổ.
%   Phụ thuộc: Image Processing Toolbox (padarray).
%   Người phụ trách: A7 – Nhật Linh

    req = {'W', 'stepFrac', 'n', 'bw', 'angBW'};
    assert(isstruct(params) && all(isfield(params, req)), ...
        'filterSTFT: params (cfg.filters.stft) cần có trường W, stepFrac, n, bw, angBW');
    blk = params.W;  stepFrac = params.stepFrac;  n = params.n;
    bw = params.bw;  angBW = params.angBW;
    assert(blk >= 8 && blk == round(blk), 'filterSTFT: W phải là số nguyên >= 8');
    assert(stepFrac > 0 && stepFrac <= 0.5, 'filterSTFT: stepFrac phải trong (0, 0.5]');
    assert(n >= 1 && n == round(n), 'filterSTFT: n phải là số nguyên dương');
    assert(bw > 0, 'filterSTFT: bw phải > 0');
    assert(angBW > 0 && angBW <= pi/2, 'filterSTFT: angBW phải trong (0, pi/2]');

    I = double(I);
    [Hh, Ww] = size(I);
    assert(isequal(size(mask), [Hh Ww]) && isequal(size(theta), [Hh Ww]) && isequal(size(freq), [Hh Ww]), ...
        'filterSTFT: I, mask, theta, freq phải cùng kích thước');
    mask = logical(mask);

    % Đệm biên một khoảng W để mọi pixel gốc được phủ đủ trọng số cửa sổ
    Ipad = padarray(I,     [blk blk], 'symmetric');
    Mpad = padarray(mask,  [blk blk], 'replicate');
    Tpad = padarray(theta, [blk blk], 'replicate');
    Fpad = padarray(freq,  [blk blk], 'replicate');
    [Pz, Qz] = size(Ipad);

    % Cửa sổ Hann 2D (tuần hoàn) và lưới tần số của một khối (fx theo cột, fy theo hàng)
    k  = (0:blk-1)';
    w1 = 0.5 - 0.5*cos(2*pi*k/blk);
    win = w1 * w1';
    fax = ((0:blk-1) - floor(blk/2)) / blk;
    [FX, FY] = meshgrid(fax, fax);
    R   = max(sqrt(FX.^2 + FY.^2), eps);
    PHI = atan2(FY, FX);

    % Vị trí góc trên-trái của các khối (khối cuối luôn chạm mép)
    step = max(1, round(blk*stepFrac));
    rs = 1:step:(Pz - blk + 1);   if rs(end) ~= Pz - blk + 1, rs(end+1) = Pz - blk + 1; end
    cs = 1:step:(Qz - blk + 1);   if cs(end) ~= Qz - blk + 1, cs(end+1) = Qz - blk + 1; end
    hc = floor(blk/2);

    acc  = zeros(Pz, Qz);
    wsum = zeros(Pz, Qz);
    for r0 = rs
        ri = r0:r0+blk-1;
        for c0 = cs
            ci = c0:c0+blk-1;
            patch = Ipad(ri, ci);
            filt  = patch .* win;                 % mặc định: không lọc (khối ngoài ROI)

            if Mpad(r0+hc, c0+hc)
                mb = Mpad(ri, ci);
                tb = Tpad(ri, ci);
                fb = Fpad(ri, ci);
                % hướng khối: trung bình trên (cos2θ, sin2θ); tần số khối: trung vị
                th = mod(0.5*atan2(mean(sin(2*tb(mb))), mean(cos(2*tb(mb)))), pi);
                f0 = median(fb(mb & isfinite(fb)));
                if isfinite(f0) && f0 > 0
                    Hr = 1 ./ (1 + ((R.^2 - f0^2) ./ (R * bw)).^(2*n));
                    d  = abs(mod(PHI - th + pi/2, pi) - pi/2);
                    Ha = cos(pi/2 * min(d/angBW, 1)).^2 .* (d < angBW);
                    mu = sum(sum(win .* patch)) / sum(win(:));
                    F  = fftshift(fft2((patch - mu) .* win));
                    filt = real(ifft2(ifftshift(F .* (Hr .* Ha)))) + mu * win;
                end
            end

            acc(ri, ci)  = acc(ri, ci)  + filt;
            wsum(ri, ci) = wsum(ri, ci) + win;
        end
    end

    rr = blk+1:blk+Hh;  cc = blk+1:blk+Ww;
    I_enh = acc(rr, cc) ./ max(wsum(rr, cc), eps);
end
