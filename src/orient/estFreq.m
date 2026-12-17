function freq = estFreq(I, mask, theta, params)
% ESTFREQ Estimate local 2D ridge frequency map (cycles/pixel) via X-signature.
% Signature: freq = estFreq(I, mask, theta, params)
% Inputs:
%   I      - double HxW, 1-channel grayscale fingerprint image in [0, 1]
%   mask   - logical HxW, true inside ROI
%   theta  - double HxW, orientation angle in [0, pi) rad (perpendicular to ridge)
%   params - struct (cfg.freq) with fields: default (1/9), range ([1/15, 1/5]),
%            and optional blockSize (16), winLength (32)
% Outputs:
%   freq   - double HxW, local ridge frequency in cycles/pixel within params.range
% Owner: A4 (Thanh Cuong)

    if nargin < 2 || isempty(mask)
        mask = true(size(I));
    else
        mask = logical(mask);
    end

    if nargin < 4 || isempty(params)
        params = struct();
    end

    if isfield(params, 'default') && ~isempty(params.default)
        defaultFreq = params.default;
    else
        defaultFreq = 1 / 9;
    end

    if isfield(params, 'range') && numel(params.range) == 2
        freqRange = sort(params.range);
    else
        freqRange = [1/15, 1/5];
    end

    if isfield(params, 'blockSize') && ~isempty(params.blockSize)
        blockSize = params.blockSize;
    else
        blockSize = 16;
    end

    if isfield(params, 'winLength') && ~isempty(params.winLength)
        winLength = params.winLength;
    else
        winLength = 32;
    end

    I = double(I);
    theta = double(theta);
    [rows, cols] = size(I);

    minWaveLength = 1.0 / freqRange(2);
    maxWaveLength = 1.0 / freqRange(1);

    halfB = floor(blockSize / 2);
    halfW = floor(winLength / 2);
    % u: perpendicular to ridge (along theta), v: along ridge (theta + pi/2)
    [uGrid, vGrid] = meshgrid(-halfW:halfW-1, -halfB:halfB-1);

    numBlocksR = ceil(rows / blockSize);
    numBlocksC = ceil(cols / blockSize);
    freqBlock = zeros(numBlocksR, numBlocksC);
    validBlock = false(numBlocksR, numBlocksC);

    for br = 1:numBlocksR
        rStart = (br - 1) * blockSize + 1;
        rEnd   = min(br * blockSize, rows);
        rCenter = 0.5 * (rStart + rEnd);

        for bc = 1:numBlocksC
            cStart = (bc - 1) * blockSize + 1;
            cEnd   = min(bc * blockSize, cols);
            cCenter = 0.5 * (cStart + cEnd);

            blockMask = mask(rStart:rEnd, cStart:cEnd);
            if mean(blockMask(:)) < 0.25
                continue;
            end

            blockTheta = theta(rStart:rEnd, cStart:cEnd);
            validAngles = blockTheta(blockMask);
            ori = mod(0.5 * atan2(mean(sin(2 * validAngles)), mean(cos(2 * validAngles))), pi);

            % Rotate window: +u along (cos(ori), sin(ori)), +v along (-sin(ori), cos(ori))
            X_rot = cCenter + uGrid * cos(ori) - vGrid * sin(ori);
            Y_rot = rCenter + uGrid * sin(ori) + vGrid * cos(ori);

            rotWin = interp2(I, X_rot, Y_rot, 'linear', NaN);

            % Average along ridge direction (rows of rotWin, dimension 1) -> 1D x-signature
            xSig = mean(rotWin, 1, 'omitnan');

            if sum(~isnan(xSig)) < winLength * 0.7
                continue;
            end

            % Fill edge NaNs using nearest valid sample
            validIdx = find(~isnan(xSig));
            xSig = interp1(validIdx, xSig(validIdx), 1:winLength, 'nearest', 'extrap');

            % Smooth 1D signature lightly to suppress noise peaks
            xSigSmooth = conv(xSig, [1 2 1] / 4, 'same');

            [~, peakLocs] = findpeaks(xSigSmooth, 'MinPeakDistance', max(2, floor(minWaveLength)));

            if numel(peakLocs) >= 2
                waveLength = (peakLocs(end) - peakLocs(1)) / (numel(peakLocs) - 1);
                if waveLength >= minWaveLength && waveLength <= maxWaveLength
                    freqBlock(br, bc) = 1.0 / waveLength;
                    validBlock(br, bc) = true;
                end
            end
        end
    end

    nValid = nnz(validBlock);
    if nValid >= 3
        try
            [bcGrid, brGrid] = meshgrid(1:numBlocksC, 1:numBlocksR);
            F_interp = scatteredInterpolant(bcGrid(validBlock), brGrid(validBlock), ...
                freqBlock(validBlock), 'natural', 'nearest');
            freqBlockFilled = F_interp(bcGrid, brGrid);
        catch
            freqBlockFilled = median(freqBlock(validBlock)) * ones(numBlocksR, numBlocksC);
        end
    elseif nValid >= 1
        freqBlockFilled = median(freqBlock(validBlock)) * ones(numBlocksR, numBlocksC);
    else
        freqBlockFilled = ones(numBlocksR, numBlocksC) * defaultFreq;
    end

    freqBlockFilled(~isfinite(freqBlockFilled)) = defaultFreq;
    freqBlockFilled = min(max(freqBlockFilled, freqRange(1)), freqRange(2));

    freqBlockSmooth = imgaussfilt(freqBlockFilled, 1.0);
    freq = imresize(freqBlockSmooth, [rows, cols], 'bilinear');

    freq(~isfinite(freq)) = defaultFreq;
    freq = min(max(freq, freqRange(1)), freqRange(2));
    freq(~mask) = defaultFreq;
end
