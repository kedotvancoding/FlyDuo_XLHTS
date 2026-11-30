function bank = genNoisyBank(I, imgName, cfg, types)
%GENNOISYBANK Sinh bo anh nhieu tu mot anh sach.
%   bank = genNoisyBank(I, imgName, cfg)         % cfg.noise.typesV1 (M1)
%   bank = genNoisyBank(I, imgName, cfg, cfg.noise.typesGrid)   % luoi chinh
%   bank = genNoisyBank(I, imgName, cfg, cfg.noise.typesAll)    % them nhieu kho
%   Moi phan tu: image, type, levelIdx, level, seed, img
%   Ket qua xac dinh (cung anh/loai/muc/baseSeed -> cung nhieu).
if nargin < 3 || isempty(cfg), cfg = struct(); end
L  = noiseLevels(cfg);
nz = struct();
if isstruct(cfg) && isfield(cfg, 'noise'), nz = cfg.noise; end

baseSeed = pick(nz, 'baseSeed', 0);
nL       = pick(nz, 'nLevels', 3);
if nargin < 4 || isempty(types)
    types = pick(nz, 'typesV1', {'awgn', 'saltpepper', 'speckle'});
end

bank = struct('image', {}, 'type', {}, 'levelIdx', {}, ...
    'level', {}, 'seed', {}, 'img', {});
for t = 1:numel(types)
    ty = types{t};
    lv = L.(ty);
    lv = lv(1:min(nL, numel(lv)));
    for j = 1:numel(lv)
        sd = noiseSeed(imgName, ty, lv(j), baseSeed);
        op = typeOpts(nz, ty, j);
        bank(end+1) = struct('image', imgName, 'type', ty, 'levelIdx', j, ...
            'level', lv(j), 'seed', sd, ...
            'img', addNoise(I, ty, lv(j), sd, op)); %#ok<AGROW>
    end
end
end

function op = typeOpts(nz, ty, j)
op = struct();
switch ty
    case 'blur'
        c = pick(nz, 'blur', struct());
        if isfield(c, 'contrast') && numel(c.contrast) >= j
            op.contrast = c.contrast(j);
        else
            d = [0.85 0.70 0.55];  op.contrast = d(min(j, 3));
        end
    case 'periodic'
        c = pick(nz, 'periodic', struct());
        if isfield(c, 'fIn'),   op.fIn   = c.fIn;   end
        if isfield(c, 'fOut'),  op.fOut  = c.fOut;  end
        if isfield(c, 'angle'), op.angle = c.angle; end
end
end

function v = pick(s, name, default)
if isstruct(s) && isfield(s, name), v = s.(name); else, v = default; end
end