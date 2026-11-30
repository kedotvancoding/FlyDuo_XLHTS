function L = noiseLevels(cfg)
%NOISELEVELS Cac muc nhieu, doc tu cfg.noise.<loai>.levels; thieu thi dung mac dinh.
L.awgn       = [0.05 0.10 0.20];   % sigma
L.saltpepper = [0.02 0.05 0.10];   % ti le pixel bi nhieu
L.speckle    = [0.04 0.10 0.20];   % phuong sai
L.blur       = [1 2 3];            % sigma Gaussian (px)
L.background = [0.2 0.4 0.6];      % bien do tan so thap
L.periodic   = [0.10 0.20 0.30];   % bien do song sin (chot o M1)
L.dry        = [0.10 0.20 0.30];   % ti le mat na lam dut van (chot o M1)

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