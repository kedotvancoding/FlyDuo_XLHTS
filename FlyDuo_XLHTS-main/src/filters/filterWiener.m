function I_enh = filterWiener(I, mask, theta, freq, params)
% FILTERWIENER Adaptive local Wiener 2D baseline (not fixed FIR).
% Usage: I_enh = filterWiener(I, mask, theta, freq, params)
% I: double HxW [0,1]; mask: logical HxW; theta: radians HxW;
% freq: cycles/pixel HxW; params.kernelSize: positive odd integer;
% params.noiseVariance (optional): nonnegative scalar; [] for auto estimate.
% I_enh: double HxW [0,1]. Owner: A5 (Ho Dat).
    validateImageMask(I,mask,theta,freq,params);
    if ~isstruct(params) || ~isscalar(params) || ~isfield(params,'kernelSize')
        error('FLYDUO_A5:Params','Set params.kernelSize in config.m.');
    end
    N = params.kernelSize;
    if ~isnumeric(N) || ~isscalar(N) || ~isfinite(N) || N<1 || mod(N,2)~=1
        error('FLYDUO_A5:KernelSize','Wiener kernelSize must be a positive odd integer.');
    end
    if isfield(params,'noiseVariance') && ~isempty(params.noiseVariance)
        v = params.noiseVariance;
        if ~isnumeric(v) || ~isscalar(v) || ~isfinite(v) || v<0
            error('FLYDUO_A5:NoiseVariance','noiseVariance must be nonnegative.');
        end
        filtered = wiener2(I,[N N],v);
    else
        filtered = wiener2(I,[N N]);
    end
    I_enh = combineROI(I,filtered,mask);
end
