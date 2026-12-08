function L = noiseLevels(cfg)
%NOISELEVELS Cac muc nhieu cua tung loai, doc tu cfg.noise.<loai>.levels.
%   L = noiseLevels(cfg)   % thieu field nao thi dung mac dinh duoi day
%   Y nghia muc: awgn = sigma | saltpepper = ti le pixel | speckle = PHUONG SAI |
%   blur = sigma Gaussian (px) | background = bien do dinh-dinh |
%   periodic = bien do moi song sin | dry = ti le mat na lam dut van.
%   Nguoi phu trach: A3 (Minh Duc)
    L.awgn       = [0.05 0.10 0.20];
    L.saltpepper = [0.02 0.05 0.10];
    L.speckle    = [0.04 0.10 0.20];
    L.blur       = [1 2 3];
    L.background = [0.2 0.4 0.6];
    L.periodic   = [0.05 0.10 0.20];
    L.dry        = [0.10 0.20 0.30];

    if nargin >= 1 && isstruct(cfg) && isfield(cfg, 'noise')
        f = fieldnames(L);
        for k = 1:numel(f)
            t = f{k};
            if isfield(cfg.noise, t) && isstruct(cfg.noise.(t)) ...
                    && isfield(cfg.noise.(t), 'levels')
                L.(t) = cfg.noise.(t).levels;
            end
        end
    end
end
