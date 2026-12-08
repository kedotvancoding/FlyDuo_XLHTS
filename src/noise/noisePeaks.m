function [P, peaks] = noisePeaks(cfg, sz, mode, img, nMax)
%NOISEPEAKS Vi tri dinh pho cua nhieu tuan hoan (de A7 thiet ke bo loc notch).
%   [P, peaks] = noisePeaks(cfg, sz)                   % giai tich (oracle) tu cfg
%   [P, peaks] = noisePeaks(cfg, sz, 'detect', img)    % do tu pho cua anh nhieu
%   [P, peaks] = noisePeaks(cfg, sz, 'detect', img, nMax)
%
%   Dau vao
%     cfg  : struct tu config(); doc cfg.noise.periodic.fIn/fOut/angle
%            (thieu thi dung 0.11 / 0.30 / pi/4, trung mac dinh cua addNoise)
%     sz   : [M N] kich thuoc anh
%     mode : 'analytic' (mac dinh) | 'detect'
%     img  : anh nhieu (chi can cho 'detect')
%     nMax : so dinh toi da tim duoc khi 'detect' (mac dinh 4 = 2 cap doi xung)
%   Dau ra
%     P     : struct array moi dinh (ca +f va -f): name, fx, fy, r, row, col
%             (row, col la chi so trong pho fftshift cua spectrum2D)
%     peaks : K x 2 [fx fy] chu ky/pixel, MOT dinh moi cap doi xung (nua mat phang
%             fx > 0), sap theo ban kinh tang. Dung truc tiep:
%               cfg.filters.notch.peaks = peaks;   % filterNotch tu them dinh doi xung
%   Nguoi phu trach: A3 (Minh Duc)

    if nargin < 3 || isempty(mode), mode = 'analytic'; end
    M = sz(1);  N = sz(2);
    P = struct('name', {}, 'fx', {}, 'fy', {}, 'r', {}, 'row', {}, 'col', {});

    switch lower(mode)
        case 'analytic'
            pc = struct();
            if isstruct(cfg) && isfield(cfg, 'noise') && isfield(cfg.noise, 'periodic')
                pc = cfg.noise.periodic;
            end
            fs  = [getf(pc, 'fIn', 0.11), getf(pc, 'fOut', 0.30)];
            ang = getf(pc, 'angle', pi/4);
            nm  = {'in', 'out'};
            for k = 1:2
                for s = [1 -1]
                    P(end+1) = mk(nm{k}, s*fs(k)*cos(ang), s*fs(k)*sin(ang), M, N); %#ok<AGROW>
                end
            end

        case 'detect'
            assert(nargin >= 4 && ~isempty(img), 'noisePeaks:img', 'mode detect can anh.');
            if nargin < 5 || isempty(nMax), nMax = 4; end
            S  = spectrum2D(img, 'Window', true, 'Plot', false);
            R  = S - conv2(S, ones(11) / 121, 'same');         % bo nen cham
            med = median(R(:));
            sg  = 1.4826 * median(abs(R(:) - med));            % do lech MAD
            fx = ((0:N-1) - floor(N/2)) / N;
            fy = ((0:M-1) - floor(M/2)) / M;
            [FX, FY] = meshgrid(fx, fy);
            R(hypot(FX, FY) <= 0.03) = -Inf;                   % bo vung gan DC
            [~, order] = sort(R(:), 'descend');
            rr = zeros(0, 1);  cc = zeros(0, 1);
            for q = 1:numel(order)
                if numel(rr) >= nMax || R(order(q)) < med + 8*sg, break; end
                [r, c] = ind2sub([M N], order(q));
                if all(abs(rr - r) + abs(cc - c) > 4)          % cach cac dinh da chon > 4 pixel
                    rr(end+1, 1) = r;  cc(end+1, 1) = c;       %#ok<AGROW>
                end
            end
            for i = 1:numel(rr)
                P(end+1) = mk('det', FX(rr(i), cc(i)), FY(rr(i), cc(i)), M, N); %#ok<AGROW>
            end

        otherwise
            error('noisePeaks:mode', 'mode phai la analytic hoac detect.');
    end

    % Mot dinh moi cap: dua ve nua mat phang fx > 0 (hoac fx = 0, fy > 0), gop dinh trung
    peaks = zeros(0, 2);
    tol = 2 / max(M, N);
    for i = 1:numel(P)
        v = [P(i).fx, P(i).fy];
        if v(1) < 0 || (abs(v(1)) < eps && v(2) < 0), v = -v; end
        if isempty(peaks) || all(hypot(peaks(:,1) - v(1), peaks(:,2) - v(2)) > tol)
            peaks(end+1, :) = v; %#ok<AGROW>
        end
    end
    if ~isempty(peaks)
        [~, o] = sort(hypot(peaks(:,1), peaks(:,2)));
        peaks = peaks(o, :);
    end
end

function p = mk(name, fx, fy, M, N)
    col = min(max(round(fx*N) + floor(N/2) + 1, 1), N);
    row = min(max(round(fy*M) + floor(M/2) + 1, 1), M);
    p = struct('name', name, 'fx', fx, 'fy', fy, 'r', hypot(fx, fy), ...
               'row', row, 'col', col);
end

function v = getf(s, name, d)
    if isstruct(s) && isfield(s, name) && ~isempty(s.(name)), v = s.(name); else, v = d; end
end
