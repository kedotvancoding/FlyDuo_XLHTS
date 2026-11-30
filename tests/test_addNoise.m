function noisy = addNoise(clean, type, level, seed, opts)
%ADDNOISE Them nhieu nhan tao vao anh sach.
%   noisy = addNoise(clean, type, level, seed)
%   noisy = addNoise(clean, type, level, seed, opts)
%
%   clean : anh double [0,1], 2D
%   type  : 'awgn' | 'speckle' | 'saltpepper' | 'blur' | 'background' |
%           'periodic' | 'dry'
%   level : awgn       -> do lech chuan sigma cua n
%           speckle    -> PHUONG SAI cua n (n ~ N(0, level))
%           saltpepper -> mat do d (ty le pixel bi thay)
%           blur       -> sigma Gaussian (px)
%           background -> bien do (dinh-dinh) thanh phan tan so thap
%           periodic   -> bien do moi song sin
%           dry        -> ty le mat na lam dut van (0..1)
%   seed  : (tuy chon) seed co dinh; rong -> khong dat seed.
%   opts  : (tuy chon) struct tham so phu
%           blur     : opts.contrast (he so giam tuong phan, mac dinh 1)
%           periodic : opts.fIn, opts.fOut (chu ky/pixel), opts.angle (rad)
%           background: opts.fc (tan so cat, chu ky/pixel, mac dinh 0.02)
%
%   AWGN: In = I + n | Speckle: In = I.*(1+n) | S&P: thay pixel bang 0/1
%   Ket qua duoc cat ve [0,1] theo quy uoc chung.

    if nargin < 5 || isempty(opts), opts = struct(); end
    validateattributes(clean, {'double'}, {'2d', 'nonempty', '>=', 0, '<=', 1}, ...
                       mfilename, 'clean');
    validateattributes(level, {'numeric'}, {'scalar', 'nonnegative'}, ...
                       mfilename, 'level');

    % Dat seed nhung khong lam hong trang thai RNG cua noi goi
    if nargin >= 4 && ~isempty(seed)
        prev = rng;
        rng(seed, 'twister');
        restoreRng = onCleanup(@() rng(prev)); %#ok<NASGU>
    end

    [M, N] = size(clean);

    switch lower(type)
        case 'awgn'
            noisy = clean + level * randn(M, N);              % level = sigma

        case 'speckle'
            noisy = clean .* (1 + sqrt(level) * randn(M, N)); % level = phuong sai

        case {'saltpepper', 'salt_pepper', 'sp'}
            assert(level <= 1, 'addNoise:level', 'Mat do salt&pepper phai <= 1.');
            u = rand(M, N);
            noisy = clean;
            noisy(u <  level/2)             = 0;              % pepper
            noisy(u >= level/2 & u < level) = 1;              % salt

        case 'blur'                                           % mo/uot
            c  = getopt(opts, 'contrast', 1);
            Ib = gaussBlur(clean, level);
            m  = mean(Ib(:));
            noisy = m + c * (Ib - m);                         % giam tuong phan

        case 'background'                                     % nen khong deu
            fc = getopt(opts, 'fc', 0.02);
            fy = [0:ceil(M/2)-1, -floor(M/2):-1]' / M;
            fx = [0:ceil(N/2)-1, -floor(N/2):-1]  / N;
            H  = exp(-(fy.^2 + fx.^2) / (2*fc^2));            % low-pass Gauss
            f  = real(ifft2(fft2(randn(M, N)) .* H));
            f  = f - mean(f(:));
            f  = 0.5 * f / (max(abs(f(:))) + eps);            % trong [-0.5, 0.5]
            noisy = clean + level * f;                        % dinh-dinh = level

        case 'periodic'                                       % nhieu tuan hoan
            fIn  = getopt(opts, 'fIn',  0.11);
            fOut = getopt(opts, 'fOut', 0.30);
            ang  = getopt(opts, 'angle', pi/4);
            [X, Y] = meshgrid(1:N, 1:M);
            u  = X * cos(ang) + Y * sin(ang);
            p1 = 2*pi*rand;  p2 = 2*pi*rand;
            noisy = clean + level * (sin(2*pi*fIn*u + p1) + sin(2*pi*fOut*u + p2));

        case 'dry'                                            % kho, dut van
            g = gaussBlur(randn(M, N), 1.5);                  % mat na ngau nhien
            s = sort(g(:), 'descend');
            thr = s(max(1, round(level * numel(s))));
            m = double(g >= thr);                             % ~level pixel
            Ib = gaussBlur(clean, 6);                         % nen cuc bo, xoa van
            noisy = clean .* (1 - m) + Ib .* m;

        otherwise
            error('addNoise:type', 'Loai nhieu khong hop le: "%s".', type);
    end

    noisy = min(max(noisy, 0), 1);
end

function v = getopt(opts, name, default)
    if isstruct(opts) && isfield(opts, name) && ~isempty(opts.(name))
        v = opts.(name);
    else
        v = default;
    end
end

function out = gaussBlur(I, s)
%GAUSSBLUR Loc Gauss tach duoc, bien lap lai, khong can toolbox.
    if s <= 0, out = I; return; end
    [M, N] = size(I);
    r = ceil(3 * s);
    x = -r:r;
    g = exp(-x.^2 / (2*s^2));  g = g / sum(g);
    P = I([ones(1, r), 1:M, M*ones(1, r)], [ones(1, r), 1:N, N*ones(1, r)]);
    out = conv2(g(:), g(:)', P, 'valid');
end
