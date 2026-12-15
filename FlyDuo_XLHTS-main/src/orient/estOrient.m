function [theta, coh] = estOrient(I, mask, params)
% ESTORIENT Estimate local ridge orientation (perpendicular to ridge) and coherence.
% Signature: [theta, coh] = estOrient(I, mask, params)
% Inputs:
%   I      - double HxW, 1-channel grayscale fingerprint image in [0, 1]
%   mask   - logical HxW, true inside ROI
%   params - struct (cfg.orient) with fields: blockSize (16), smoothSigma (8)
% Outputs:
%   theta  - double HxW, orientation angle in [0, pi) rad (gradient direction, no +pi/2)
%   coh    - double HxW, orientation coherence in [0, 1]
% Owner: A4 (Thanh Cuong)

    if nargin < 2 || isempty(mask)
        mask = true(size(I));
    else
        mask = logical(mask);
    end

    if nargin < 3 || isempty(params)
        params = struct();
    end

    if isfield(params, 'blockSize') && ~isempty(params.blockSize)
        blockSize = params.blockSize;
    else
        blockSize = 16;
    end

    if isfield(params, 'smoothSigma') && ~isempty(params.smoothSigma)
        smoothSigma = params.smoothSigma;
    elseif isfield(params, 'smoothFactor') && ~isempty(params.smoothFactor)
        smoothSigma = params.smoothFactor * (blockSize / 2);
    else
        smoothSigma = 8;
    end

    I = double(I);

    hPre = gaussianKernel2D(5, 1.0);
    I_smooth = conv2(I, hPre, 'same');

    sobelX = [-1 0 1; -2 0 2; -1 0 1] / 8;
    sobelY = [-1 -2 -1; 0 0 0; 1 2 1] / 8;
    Gx = conv2(I_smooth, sobelX, 'same');
    Gy = conv2(I_smooth, sobelY, 'same');

    hBlock = gaussianKernel2D(blockSize, blockSize / 3);
    Gxx = conv2(Gx.^2, hBlock, 'same');
    Gyy = conv2(Gy.^2, hBlock, 'same');
    Gxy = conv2(Gx .* Gy, hBlock, 'same');

    numCoh = sqrt((Gxx - Gyy).^2 + 4 * (Gxy.^2));
    denCoh = (Gxx + Gyy) + eps;
    coh = min(max(numCoh ./ denCoh, 0), 1);

    sin2Theta = 2 * Gxy;
    cos2Theta = Gxx - Gyy;

    kSize = 2 * ceil(3 * smoothSigma) + 1;
    hSmooth = gaussianKernel2D(kSize, smoothSigma);
    sin2Theta_s = conv2(sin2Theta, hSmooth, 'same');
    cos2Theta_s = conv2(cos2Theta, hSmooth, 'same');

    theta = mod(0.5 * atan2(sin2Theta_s, cos2Theta_s), pi);

    theta(~mask) = 0;
    coh(~mask) = 0;
end

function h = gaussianKernel2D(kSize, sigma)
    half = floor(kSize / 2);
    [x, y] = meshgrid(-half:half, -half:half);
    h = exp(-(x.^2 + y.^2) / (2 * sigma^2));
    h = h / sum(h(:));
end
