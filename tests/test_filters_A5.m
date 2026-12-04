% TEST_FILTERS_A5 Independent executable tests for A5 baselines and FIR.
% Usage from any current folder: run('path/to/tests/test_filters_A5.m')
% Owner: A5 (Ho Dat). PASS or error. Requires Image Processing Toolbox.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'src','filters'));
try
    % Fixed deterministic fixture; configuration values belong to tests only.
    [X,Y] = meshgrid(1:40,1:40);
    I = min(max(0.5+0.25*cos(2*pi*0.12*X)+0.05*cos(2*pi*0.07*Y),0),1);
    mask = true(size(I)); mask(1:3,:) = false;
    theta = zeros(size(I)); freq = 0.12*ones(size(I));
    P = struct('kernelSize',3);
    out3 = filterMean(I,mask,theta,freq,P);
    expected3 = imfilter(I,ones(3,3)/9,'symmetric','same','conv');
    assert(max(abs(out3(mask)-expected3(mask)))<1e-12);
    assert(isequal(out3(~mask),I(~mask)));
    P.kernelSize=5;
    out5 = filterMean(I,mask,theta,freq,P);
    expected5 = imfilter(I,ones(5,5)/25,'symmetric','same','conv');
    assert(max(abs(out5(mask)-expected5(mask)))<1e-12);
    assert(norm(out3(:)-out5(:))>1e-6);
    P = struct('kernelSize',5,'sigma',1);
    g = filterGauss(I,mask,theta,freq,P);
    P = struct('kernelSize',3);
    med = filterMedian(I,mask,theta,freq,P);
    P = struct('kernelSize',5,'noiseVariance',[]);
    wien = filterWiener(I,mask,theta,freq,P);
    outputs={out3,out5,g,med,wien};
    for k=1:numel(outputs)
        o=outputs{k};
        assert(isa(o,'double') && isequal(size(o),size(I)));
        assert(all(isfinite(o(:))) && all(o(:)>=0 & o(:)<=1));
        assert(isequal(o(~mask),I(~mask)));
    end
    windows={'rect','bartlett','hann','hamming','blackman'};
    Ns=[9 15 21 31];
    for nIdx=1:numel(Ns)
        for winIdx=1:numel(windows)
            h=designBP(0.08,0.20,Ns(nIdx),windows{winIdx});
            assert(iscolumn(h) && numel(h)==Ns(nIdx));
            assert(all(isfinite(h)) && isreal(h));
            assert(max(abs(h-flipud(h)))<1e-12);
            [H,~]=freqz(h,1,512);
            assert(all(isfinite(H)));
        end
    end
    bad=false;
    try
        filterMean(I,mask,zeros(4),freq,struct('kernelSize',3));
    catch
        bad=true;
    end
    assert(bad,'Mismatched theta must raise an error.');
    fprintf('PASS test_filters_A5: Mean 3x3/5x5, Gauss, Median, Wiener, 5 windows x 4 N, freqz.\n');
catch ME
    fprintf(2,'FAIL test_filters_A5: %s\n',ME.message);
    rethrow(ME);
end
