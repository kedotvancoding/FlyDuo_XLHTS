function I_enh = filterButter(I, ~, ~, ~, params)
% FILTERBUTTER  Lọc thông thấp Butterworth trong miền tần số (có zero-padding).
%   I_enh = filterButter(I, mask, theta, freq, params)

 
    assert(isstruct(params) && isfield(params, 'fc') && isfield(params, 'n'), ...
        'filterButter: params (cfg.filters.butter) cần có trường fc và n');
    fc = params.fc;
    n  = params.n;
    assert(fc > 0 && fc <= 0.5, 'filterButter: fc phải nằm trong (0, 0.5] chu kỳ/pixel');
    assert(n >= 1 && n == round(n), 'filterButter: n phải là số nguyên dương');
    usePad = ~isfield(params, 'usePad') || params.usePad;
 
    I = double(I);
    m0 = mean(I(:));      % A1 sửa
    I = I - m0;          % A1 sửa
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
    D = sqrt(FX.^2 + FY.^2);
 
    % Bộ lọc Butterworth thông thấp, rồi FFT -> nhân -> IFFT
    Hf = 1 ./ (1 + (D ./ fc).^(2*n));
    G  = real(ifft2(ifftshift(fftshift(fft2(Ip)) .* Hf)));
 
    % Cắt về kích thước gốc
    I_enh = G(info.rows, info.cols) + m0; % A1 sửa
end

