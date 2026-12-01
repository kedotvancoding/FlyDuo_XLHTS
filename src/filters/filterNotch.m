function [out, H] = notchFilter(I, peaks, D0, n, usePad)


    if nargin < 5, usePad = true; end
    assert(size(peaks, 2) == 2, 'peaks phai la ma tran K x 2 [fu fv]');
    assert(D0 > 0, 'D0 phai > 0');
    assert(n >= 1 && n == round(n), 'n phai la so nguyen duong');

    I = im2double(I);
    [M, N] = size(I);

    % Buoc 1: zero-padding
    if usePad
        Ip = zeroPad(I);
    else
        Ip = I;
    end
    [P, Q] = size(Ip);

    % Buoc 2: luoi tan so (chu ky/pixel), tam o 0 sau fftshift
    fu = ((0:P-1) - floor(P/2)) / P;
    fv = ((0:Q-1) - floor(Q/2)) / Q;
    [FV, FU] = meshgrid(fv, fu);

    % Buoc 3: xay bo loc notch reject (tich cac cap dinh doi xung)
    H = ones(P, Q);
    for k = 1:size(peaks, 1)
        u0 = peaks(k, 1);
        v0 = peaks(k, 2);
        D1 = sqrt((FU - u0).^2 + (FV - v0).^2);
        D2 = sqrt((FU + u0).^2 + (FV + v0).^2);
        H = H .* (1 ./ (1 + (D0 ./ max(D1, eps)).^(2*n))) ...
               .* (1 ./ (1 + (D0 ./ max(D2, eps)).^(2*n)));
    end

    % Buoc 4: FFT -> nhan H -> IFFT
    F = fftshift(fft2(Ip));
    G = real(ifft2(ifftshift(F .* H)));

    % Buoc 5: cat ve kich thuoc goc
    out = G(1:M, 1:N);
end
