% TEST_FILTERFIRW_A5 Unit tests for week-2 oriented FIR-W bank.
% Usage: run('/absolute/path/to/repo/tests/test_filterFIRW_A5.m')
% Owner: A5 (Ho Dat). Prints PASS or throws an error.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'src','filters'));
try
    [X,Y] = meshgrid(1:96,1:96);
    f0 = 0.12;
    I = 0.5 + 0.2*cos(2*pi*f0*X);
    mask = true(size(I));
    mask(1:4,:) = false;
    mask(:,1:4) = false;
    theta = zeros(size(I));
    freq = f0*ones(size(I));
    P = struct('window','hamming','N',21,'nTheta',16, ...
               'bpRel',0.4,'lpCut',0.05);

    out = filterFIRW(I,mask,theta,freq,P);
    assert(isequal(size(out),size(I)) && isa(out,'double'));
    assert(all(isfinite(out(:))) && all(out(:)>=0 & out(:)<=1));
    assert(isequal(out(~mask),I(~mask)), 'Outside ROI must not change.');
    interior = false(size(I)); interior(25:72,25:72) = true;
    assert(std(out(interior)) > 0.08, ...
        'The designed filter should preserve its target ridge frequency.');

    % All 16 orientation bins, including directions near pi.
    theta = mod(pi*(X-1)/(size(I,2)-1),pi);
    out = filterFIRW(I,mask,theta,freq,P);
    assert(all(isfinite(out(:))) && isequal(out(~mask),I(~mask)));

    % Optional frequency bank: two centers and spatial frequency selection.
    P.freqCenters = [0.10 0.15];
    freq(:,49:end) = 0.15;
    out = filterFIRW(I,mask,theta,freq,P);
    assert(all(isfinite(out(:))) && isequal(out(~mask),I(~mask)));

    % N sweep and all five windows, smaller image to keep run time low.
    I2 = I(1:40,1:40); m2 = true(size(I2));
    th2 = zeros(size(I2)); fr2 = f0*ones(size(I2));
    windows = {'rect','bartlett','hann','hamming','blackman'};
    for n = [9 15 21 31]
        for k = 1:numel(windows)
            P = struct('window',windows{k},'N',n,'nTheta',16, ...
                       'bpRel',0.4,'lpCut',0.05);
            out = filterFIRW(I2,m2,th2,fr2,P);
            assert(isequal(size(out),size(I2)) && all(isfinite(out(:))));
        end
    end
    assert(isequal(filterFIRW(I, false(size(I)), zeros(size(I)), ...
             zeros(size(I)), P),I), 'Empty ROI must preserve image.');

    % Bad parameters must fail.
    P.N = 20;
    didError = false;
    try
        filterFIRW(I2,m2,th2,fr2,P);
    catch
        didError = true;
    end
    assert(didError,'Even N must be rejected.');
    fprintf('PASS test_filterFIRW_A5: 16 directions, frequency bank, N, windows, ROI.\n');
catch ME
    fprintf(2,'FAIL test_filterFIRW_A5: %s\n',ME.message);
    rethrow(ME);
end
