function validateImageMask(I, mask, theta, freq, params)
% VALIDATEIMAGEMASK Check the FLYDUO input convention for A5 filters.
% Usage: validateImageMask(I, mask, theta, freq, params)
% I: double HxW grayscale in [0,1]; mask: logical HxW.
% theta: double HxW radians in [0,pi); freq: double HxW cycles/pixel.
% params.freqRange (optional): valid [min max] range supplied by config.
% Owner: A5 (Ho Dat). No output; errors on invalid inputs.
    if ~isa(I,'double') || ~ismatrix(I) || ~isreal(I) || isempty(I) || ...
            any(~isfinite(I(:))) || any(I(:)<0 | I(:)>1)
        error('FLYDUO_A5:Image','I must be finite real double HxW in [0,1].');
    end
    if ~islogical(mask) || ~isequal(size(mask),size(I))
        error('FLYDUO_A5:Mask','mask must be logical and same size as I.');
    end
    if ~isa(theta,'double') || ~isreal(theta) || ~isequal(size(theta),size(I)) || ...
            any(~isfinite(theta(:))) || any(theta(:)<0 | theta(:)>=pi)
        error('FLYDUO_A5:Theta','theta must be double HxW, finite, in [0,pi).');
    end
    if ~isa(freq,'double') || ~isreal(freq) || ~isequal(size(freq),size(I)) || ...
            any(~isfinite(freq(:))) || any(freq(:)<0)
        error('FLYDUO_A5:Freq','freq must be finite nonnegative double HxW.');
    end
    if nargin >= 5 && isfield(params,'freqRange') && ~isempty(params.freqRange)
        range = params.freqRange;
        if ~isnumeric(range) || ~isreal(range) || numel(range)~=2 || ...
                any(~isfinite(range)) || range(1)<0 || range(2)<range(1)
            error('FLYDUO_A5:FreqRange','params.freqRange must be [min max].');
        end
        valid = mask;
        if any(freq(valid)<range(1) | freq(valid)>range(2))
            error('FLYDUO_A5:FreqRange','ROI frequencies outside configured range.');
        end
    end
end
