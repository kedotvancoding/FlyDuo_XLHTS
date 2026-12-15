function I_enh = filterMean(I, mask, theta, freq, params)
% FILTERMEAN Moving-average 2D baseline (3x3 or 5x5).
% Usage: I_enh = filterMean(I, mask, theta, freq, params)
% I: double HxW [0,1]; mask: logical HxW; theta: radians HxW;
% freq: cycles/pixel HxW; params.kernelSize: 3 or 5 (required).
% I_enh: double HxW [0,1]. Owner: A5 (Ho Dat).
    validateImageMask(I,mask,theta,freq,params);
    if ~isstruct(params) || ~isscalar(params) || ~isfield(params,'kernelSize')
        error('FLYDUO_A5:Params','Set params.kernelSize in config.m.');
    end
    N = params.kernelSize;
    if ~isnumeric(N) || ~isscalar(N) || ~ismember(N,[3,5])
        error('FLYDUO_A5:KernelSize','Mean kernelSize must be 3 or 5.');
    end
    kernel = ones(N,N)/(N*N);
    filtered = imfilter(I,kernel,'symmetric','same','conv');
    I_enh = combineROI(I,filtered,mask);
end
