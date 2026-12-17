function I_enh = filterNotch(I, ~, ~, ~, params)
% FILTERNOTCH  Lọc notch Butterworth (reject) khử nhiễu tuần hoàn trong miền tần số.
%   I_enh = filterNotch(I, mask, theta, freq, params)
%

    assert(isstruct(params) && isfield(params, 'peaks') && isfield(params, 'D0') && isfield(params, 'n'), ...
        'filterNotch: params (cfg.filters.notch) cần có trường peaks, D0 và n');
    peaks = params.peaks;
    D0 = params.D0;
    n  = params.n;
    assert(D0 > 0, 'filterNotch: D0 phải > 0');
    assert(n >= 1 && n == round(n), 'filterNotch: n phải là số nguyên dương');
    assert(isempty(peaks) || size(peaks, 2) == 2, 'filterNotch: peaks phải là ma trận K×2 [fx fy]');
    usePad = ~isfield(params, 'usePad') || params.usePad;
 
    I = double(I);
    if isempty(peaks)
        I_enh = I;
        return;
    end
    m0 = mean(I(:));    % A1 sua: tru trung binh sau nhanh rong, truoc khi dem 0
    I = I - m0;
    [H, W] = size(I);
 
    % Zero-padding để tránh wrap-around
    if usePad
        [Ip, info] = zeroPad(I);
    else
        Ip = I;
        info.rows = 1:H;  info.cols = 1:W;
    end
    [P, Q] = size(Ip);
 
    % Lưới tần số (chu kỳ/pixel), tâm = 0 sau fftshift. fx theo cột, fy theo hàng.
    fy = ((0:P-1) - floor(P/2)) / P;
    fx = ((0:Q-1) - floor(Q/2)) / Q;
    [FX, FY] = meshgrid(fx, fy);
 
    % Bộ lọc notch reject: tích các cặp đỉnh đối xứng
    Hf = ones(P, Q);
    for k = 1:size(peaks, 1)
        fx0 = peaks(k, 1);
        fy0 = peaks(k, 2);
        D1 = sqrt((FX - fx0).^2 + (FY - fy0).^2);
        D2 = sqrt((FX + fx0).^2 + (FY + fy0).^2);
        Hf = Hf .* (1 ./ (1 + (D0 ./ max(D1, eps)).^(2*n))) ...
                .* (1 ./ (1 + (D0 ./ max(D2, eps)).^(2*n)));
    end
 
    % FFT -> nhân -> IFFT, rồi cắt về kích thước gốc
    G = real(ifft2(ifftshift(fftshift(fft2(Ip)) .* Hf)));
    I_enh = G(info.rows, info.cols) + m0;       % A1 sửa
end
