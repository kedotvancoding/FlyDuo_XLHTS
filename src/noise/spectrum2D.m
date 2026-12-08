function [S, fx, fy] = spectrum2D(I, varargin)
%SPECTRUM2D Pho bien do 2D (thang log) cua anh.
%   [S, fx, fy] = spectrum2D(I)                 % tinh va ve hinh
%   [S, fx, fy] = spectrum2D(I, doPlot)         % chu ky chung (CONVENTIONS muc 3)
%   [S, fx, fy] = spectrum2D(I, 'Window', true, 'Plot', true, 'Title', 'ten')
%
%   Dau vao
%     I      : anh 2D so thuc (double/single/uint8...), khong can nam trong [0,1]
%     doPlot : logical, ve hinh hay khong (mac dinh true)
%     Ten-gia tri (co the dung thay cho doPlot):
%       'Window' true/false  nhan cua so Hann 2D truoc FFT de giam ro ri pho (mac dinh true)
%       'Plot'   true/false  ve hinh (mac dinh true)
%       'Title'  char        tieu de hinh (mac dinh '')
%   Dau ra
%     S      : log(1 + |FFT2|), da fftshift, cung kich thuoc anh (double)
%     fx, fy : truc tan so, chu ky/pixel, tu -0.5 den ~0.5 (fx theo cot, fy theo hang)
%              S(r, c) ung voi (fx(c), fy(r)); tan so 0 nam o r = floor(M/2)+1, c = floor(N/2)+1
%   Da tru trung binh (bo thanh phan DC) truoc khi tinh pho.
%   Nguoi phu trach: A3 (Minh Duc)

    doPlot = true;
    useWin = true;
    ttl    = '';
    args   = varargin;

    % Dang goi ngan spectrum2D(I, doPlot)
    if ~isempty(args) && (islogical(args{1}) || (isnumeric(args{1}) && isscalar(args{1})))
        doPlot = logical(args{1});
        args(1) = [];
    end
    if mod(numel(args), 2) ~= 0
        error('spectrum2D:args', 'Ten-gia tri phai di theo cap.');
    end
    for k = 1:2:numel(args)
        switch lower(char(args{k}))
            case 'window', useWin = logical(args{k+1});
            case 'plot',   doPlot = logical(args{k+1});
            case 'title',  ttl    = char(args{k+1});
            otherwise
                error('spectrum2D:args', 'Tham so khong hop le: %s', char(args{k}));
        end
    end

    validateattributes(I, {'numeric', 'logical'}, {'2d', 'nonempty', 'real'}, ...
                       mfilename, 'I');
    I = double(I);
    [M, N] = size(I);

    x = I - mean(I(:));
    if useWin
        wy = 0.5 * (1 - cos(2*pi*(0:M-1)'/max(M-1, 1)));
        wx = 0.5 * (1 - cos(2*pi*(0:N-1) /max(N-1, 1)));
        x  = x .* (wy * wx);
    end

    S  = log1p(abs(fftshift(fft2(x))));
    fx = ((0:N-1) - floor(N/2)) / N;
    fy = ((0:M-1) - floor(M/2)) / M;

    if doPlot
        imagesc(fx, fy, S); axis image; colormap(gca, gray); colorbar;
        xlabel('f_x (chu ky/pixel)'); ylabel('f_y (chu ky/pixel)');
        title(ttl, 'Interpreter', 'none');
    end
end
