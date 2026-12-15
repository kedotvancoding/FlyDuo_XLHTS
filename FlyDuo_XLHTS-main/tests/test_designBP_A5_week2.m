% TEST_DESIGNBP_A5_WEEK2 Verify 1-D FIR window design and freqz response.
% Usage: run('/absolute/path/to/repo/tests/test_designBP_A5_week2.m')
% Owner: A5 (Ho Dat). Requires Signal Processing Toolbox for freqz.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'src','filters'));
try
    names = {'rect','bartlett','hann','hamming','blackman'};
    Ns = [9 15 21 31];
    for N = Ns
        for k = 1:numel(names)
            h = designBP(0.08,0.20,N,names{k});
            assert(isequal(size(h),[N 1]));
            assert(isreal(h) && all(isfinite(h)));
            assert(max(abs(h-flipud(h))) < 1e-12);
            [H,f] = freqz(h,1,2048,1);
            assert(all(isfinite(H)) && all(f>=0) && all(f<=0.5));
        end
    end
    fprintf('PASS test_designBP_A5_week2: five windows x four N, freqz.\n');
catch ME
    fprintf(2,'FAIL test_designBP_A5_week2: %s\n',ME.message);
    rethrow(ME);
end
