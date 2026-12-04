function h = designBP(f1, f2, N, win)
% DESIGNBP Design 1D linear-phase bandpass FIR by the window method (Bai 7).
% Usage: h = designBP(f1, f2, N, win)
% f1,f2: cutoff frequencies in cycles/sample, 0<f1<f2<0.5.
% N: positive odd number of taps; win: rect/bartlett/hann/hamming/blackman.
% h: N-by-1 real double, symmetric FIR coefficients.
% Owner: A5 (Ho Dat). Follows group CONVENTIONS signature.
    if ~isnumeric(f1) || ~isnumeric(f2) || ~isscalar(f1) || ...
            ~isscalar(f2) || ~isreal(f1) || ~isreal(f2) || ...
            ~isfinite(f1) || ~isfinite(f2) || ~(0<f1 && f1<f2 && f2<0.5)
        error('FLYDUO_A5:Band','Require 0 < f1 < f2 < 0.5 cycles/sample.');
    end
    if ~isnumeric(N) || ~isscalar(N) || ~isreal(N) || ~isfinite(N) || ...
            N<3 || mod(N,2)~=1
        error('FLYDUO_A5:N','N must be odd and >=3.');
    end
    if ~(ischar(win) || (isstring(win) && isscalar(win)))
        error('FLYDUO_A5:Window','win must be a text scalar.');
    end
    n = (0:N-1).';
    m = n-(N-1)/2;
    hIdeal = 2*f2*sinc(2*f2*m)-2*f1*sinc(2*f1*m);
    switch lower(char(win))
        case 'rect'
            w = ones(N,1);
        case 'bartlett'
            w = 1-abs(2*m/(N-1));
        case 'hann'
            w = 0.5-0.5*cos(2*pi*n/(N-1));
        case 'hamming'
            w = 0.54-0.46*cos(2*pi*n/(N-1));
        case 'blackman'
            w = 0.42-0.5*cos(2*pi*n/(N-1))+0.08*cos(4*pi*n/(N-1));
        otherwise
            error('FLYDUO_A5:Window','Use rect/bartlett/hann/hamming/blackman.');
    end
    h = hIdeal.*w;
    % Symmetric coefficients => linear-phase FIR. No extra gain normalization:
    % this is exactly the window-method h[n]=hIdeal[n]*w[n] in Bai 7.
end
