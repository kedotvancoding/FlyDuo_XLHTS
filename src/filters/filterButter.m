%% system
clc; clear; close all;
function out = butterLP(I, fc, n, usePad)


    if nargin < 4, usePad = true; end
    assert(fc > 0 && fc <= 0.5, 'fc phai nam trong (0, 0.5] chu ky/pixel');
    assert(n >= 1 && n == round(n), 'n phai la so nguyen duong');

    I = im2double(I);
    [M, N] = size(I);

    % Buoc 1: zero-padding (goi ham rieng)
    if usePad
        Ip = zeroPad(I);            % 2M x 2N
    else
        Ip = I;                     % M x N
    end
    [P, Q] = size(Ip);

    % Buoc 2: luoi tan so (chu ky/pixel), tam o 0 sau fftshift
    fu = ((0:P-1) - floor(P/2)) / P;
    fv = ((0:Q-1) - floor(Q/2)) / Q;
    [FV, FU] = meshgrid(fv, fu);
    D = sqrt(FU.^2 + FV.^2);

    % Buoc 3: bo loc Butterworth
    H = 1 ./ (1 + (D ./ fc).^(2*n));

    % Buoc 4: FFT -> nhan H -> IFFT
    F = fftshift(fft2(Ip));
    G = real(ifft2(ifftshift(F .* H)));

    % Buoc 5: cat ve kich thuoc goc
    out = G(1:M, 1:N);
end

