function I_enh = filterFIRW(I, mask, theta, freq, params)
% FILTERFIRW Oriented 2-D FIR window filter bank for fingerprint ridges.
% Usage: I_enh = filterFIRW(I, mask, theta, freq, params)
% I: real double HxW grayscale image in [0,1]; mask: logical HxW ROI.
% theta: real double HxW [0,pi), GRADIENT direction across ridges.
% freq: real double HxW, cycles/pixel. All maps have identical size.
% params (from cfg.filters.firw):
%   window: rect/bartlett/hann/hamming/blackman
%   N: ODD number of taps in each 2-D dimension (>=3)
%   nTheta: number of orientation bins (16 for week 2)
%   bpRel: fractional full band width around local frequency, 0<bpRel<2
%   lpCut: along-ridge lowpass cutoff (0,0.5) cycles/pixel
% Optional params.freqCenters: positive increasing frequencies (<0.5),
%   providing a 16 x nFreq bank. If absent, median ROI frequency is used.
% Output I_enh: double HxW [0,1], original pixels outside ROI.
% Owner: A5 (Ho Dat). Only Image Processing Toolbox required.
%
% Direction convention: xp = X*cos(theta)+Y*sin(theta) (across ridges),
% yp = -X*sin(theta)+Y*cos(theta) (along ridges). The 2-D FIR kernel
% samples windowed ideal bandpass in xp and lowpass in yp, then removes
% residual DC and scales response to unity at the desired ridge frequency.

    validateImageMask(I, mask, theta, freq, params);
    if ~isstruct(params) || ~isscalar(params)
        error('FLYDUO_A5:FIRWParams', 'params must be a scalar struct.');
    end
    fields = {'window','N','nTheta','bpRel','lpCut'};
    for q = 1:numel(fields)
        if ~isfield(params,fields{q}) || isempty(params.(fields{q}))
            error('FLYDUO_A5:FIRWParams', 'Missing params.%s.',fields{q});
        end
    end
    N = params.N;
    T = params.nTheta;
    rel = params.bpRel;
    lp = params.lpCut;
    win = params.window;
    if ~isnumeric(N) || ~isscalar(N) || ~isreal(N) || ~isfinite(N) || ...
            N < 3 || mod(N,2) ~= 1
        error('FLYDUO_A5:FIRWN','params.N must be an odd integer >= 3.');
    end
    if ~isnumeric(T) || ~isscalar(T) || ~isreal(T) || ~isfinite(T) || ...
            T < 1 || mod(T,1) ~= 0
        error('FLYDUO_A5:FIRWTheta','params.nTheta must be a positive integer.');
    end
    if ~isnumeric(rel) || ~isscalar(rel) || ~isreal(rel) || ~isfinite(rel) || ...
            rel <= 0 || rel >= 2
        error('FLYDUO_A5:FIRWBand','params.bpRel must satisfy 0<bpRel<2.');
    end
    if ~isnumeric(lp) || ~isscalar(lp) || ~isreal(lp) || ~isfinite(lp) || ...
            lp <= 0 || lp >= 0.5
        error('FLYDUO_A5:FIRWLowpass','params.lpCut must be in (0,0.5).');
    end
    if ~(ischar(win) || (isstring(win) && isscalar(win)))
        error('FLYDUO_A5:FIRWWindow','params.window must be text.');
    end
    win = lower(char(win));
    if ~ismember(win,{'rect','bartlett','hann','hamming','blackman'})
        error('FLYDUO_A5:FIRWWindow','Unknown FIR window name.');
    end
    if ~any(mask(:))
        I_enh = I;
        return;
    end
    roiFreq = freq(mask);
    if any(~isfinite(roiFreq) | roiFreq <= 0 | roiFreq >= 0.5)
        error('FLYDUO_A5:FIRWFreq', ...
            'ROI frequencies must be positive and below Nyquist (0.5).');
    end
    if isfield(params,'freqCenters') && ~isempty(params.freqCenters)
        centers = params.freqCenters(:).';
        if ~isnumeric(centers) || ~isreal(centers) || ...
                any(~isfinite(centers)) || any(centers <= 0 | centers >= 0.5) || ...
                any(diff(centers) <= 0)
            error('FLYDUO_A5:FIRWFreqCenters', ...
                'freqCenters must be sorted unique values in (0,0.5).');
        end
    else
        % Explicit fallback: one frequency band, median observed ROI freq.
        % Set params.freqCenters in A1's config for spatially varying freq.
        centers = median(roiFreq);
    end
    if any(centers.*(1+rel/2) >= 0.5)
        error('FLYDUO_A5:FIRWBand','Upper BP cutoff >= 0.5; reduce bpRel or centers.');
    end

    [X,Y] = meshgrid(-(N-1)/2:(N-1)/2);
    dirBins = mod(round(theta * T/pi),T) + 1;
    % nearest-center assignment; supports spatial freq map if provided.
    fBins = ones(size(I));
    if numel(centers) > 1
        best = inf(size(I));
        for j = 1:numel(centers)
            err = abs(freq - centers(j));
            selected = err < best;
            fBins(selected) = j;
            best(selected) = err(selected);
        end
    end
    I_enh = I;
    % Output is centered around midgray because bandpass removes DC.
    % No filtering outside mask, in accordance with CONVENTIONS.
    for j = 1:numel(centers)
        f0 = centers(j);
        f1 = f0*(1-rel/2);
        f2 = f0*(1+rel/2);
        for t = 1:T
            selected = mask & dirBins == t & fBins == j;
            if ~any(selected(:))
                continue;
            end
            a = (t-1)*pi/T;
            xp = X*cos(a) + Y*sin(a);
            yp = -X*sin(a) + Y*cos(a);
            hBP = 2*f2*sinc(2*f2*xp)-2*f1*sinc(2*f1*xp);
            hLP = 2*lp*sinc(2*lp*yp);
            W = firwWindow(xp,(N-1)/2,win) .* ...
                firwWindow(yp,(N-1)/2,win);
            K = hBP .* hLP .* W;
            K = K - sum(K(:))/numel(K);  % remove finite-length DC leakage
            carrier = cos(2*pi*f0*xp);
            response = sum(K(:).*carrier(:));
            if abs(response) < 1e-10
                error('FLYDUO_A5:FIRWResponse', ...
                    'Kernel response too small; increase N/change band.');
            end
            K = K / response;
            enhanced = imfilter(I-0.5,K,'symmetric','same','conv') + 0.5;
            I_enh(selected) = enhanced(selected);
        end
    end
    I_enh = min(max(I_enh,0),1);
end

function w = firwWindow(z,r,kind)
% Evaluate a symmetric continuous window on a rotated coordinate.
    t = abs(z)/r;
    w = zeros(size(t));
    inside = t <= 1;
    switch kind
        case 'rect'
            w(inside) = 1;
        case 'bartlett'
            w(inside) = 1-t(inside);
        case 'hann'
            w(inside) = 0.5+0.5*cos(pi*t(inside));
        case 'hamming'
            w(inside) = 0.54+0.46*cos(pi*t(inside));
        case 'blackman'
            w(inside) = 0.42+0.5*cos(pi*t(inside))+ ...
                0.08*cos(2*pi*t(inside));
    end
end
