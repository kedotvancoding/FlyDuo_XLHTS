function I_enh = filterMedian(I, mask, theta, freq, params)
% FILTERMEDIAN Nonlinear 2D median baseline.
% Usage: I_enh = filterMedian(I, mask, theta, freq, params)
% I: double HxW [0,1]; mask: logical HxW; theta: radians HxW;
% freq: cycles/pixel HxW; params.kernelSize: positive odd integer.
% I_enh: double HxW [0,1]. Owner: A5 (Ho Dat).
    validateImageMask(I,mask,theta,freq,params);
    if ~isstruct(params) || ~isscalar(params) || ~isfield(params,'kernelSize')
        error('FLYDUO_A5:Params','Set params.kernelSize in config.m.');
    end
    N = params.kernelSize;
    if ~isnumeric(N) || ~isscalar(N) || ~isfinite(N) || N<1 || mod(N,2)~=1
        error('FLYDUO_A5:KernelSize','Median kernelSize must be a positive odd integer.');
    end
    filtered = medfilt2(I,[N N],'symmetric');
    I_enh = combineROI(I,filtered,mask);
end
