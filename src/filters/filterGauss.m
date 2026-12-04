function I_enh = filterGauss(I, mask, theta, freq, params)
% FILTERGAUSS Fixed-kernel Gaussian 2D linear smoothing baseline.
% Usage: I_enh = filterGauss(I, mask, theta, freq, params)
% I: double HxW [0,1]; mask: logical HxW; theta: radians HxW;
% freq: cycles/pixel HxW; params.kernelSize: odd integer;
% params.sigma: positive standard deviation (pixel).
% I_enh: double HxW [0,1]. Owner: A5 (Ho Dat).
    validateImageMask(I,mask,theta,freq,params);
    if ~isstruct(params) || ~isscalar(params) || ...
            ~isfield(params,'kernelSize') || ~isfield(params,'sigma')
        error('FLYDUO_A5:Params','Set kernelSize and sigma in config.m.');
    end
    N = params.kernelSize; sigma = params.sigma;
    if ~isnumeric(N) || ~isscalar(N) || ~isfinite(N) || N<1 || mod(N,2)~=1
        error('FLYDUO_A5:KernelSize','Gaussian kernelSize must be a positive odd integer.');
    end
    if ~isnumeric(sigma) || ~isscalar(sigma) || ~isfinite(sigma) || sigma<=0
        error('FLYDUO_A5:Sigma','Gaussian sigma must be positive.');
    end
    c = -(N-1)/2:(N-1)/2;
    [X,Y] = meshgrid(c,c);
    kernel = exp(-(X.^2+Y.^2)/(2*sigma^2));
    kernel = kernel/sum(kernel(:));
    filtered = imfilter(I,kernel,'symmetric','same','conv');
    I_enh = combineROI(I,filtered,mask);
end
