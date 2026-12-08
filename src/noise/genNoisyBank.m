function bank = genNoisyBank(I, imgId, cfg, types)
%GENNOISYBANK Sinh bo anh nhieu (cac loai x nLevels muc) tu MOT anh sach.
%   bank = genNoisyBank(I, imgIdx, cfg)                       % cfg.noise.typesV1 (M1)
%   bank = genNoisyBank(I, imgIdx, cfg, cfg.noise.typesGrid)  % luoi chinh
%   bank = genNoisyBank(I, imgIdx, cfg, cfg.noise.typesAll)   % them nhieu kho
%
%   Dau vao
%     I      : anh sach double [0,1] (da qua prepImage)
%     imgId  : so thu tu anh trong file danh sach (giong run_all). Neu la ten file
%              (char) va cfg khong co seedFor thi seed lay tu noiseSeed.
%     cfg    : struct tu config() (dung cfg.noise, cfg.seedFor)
%     types  : cell ten loai nhieu (mac dinh cfg.noise.typesV1)
%   Dau ra
%     bank(k) : image, type, typeIdx, levelIdx, level, seed, img
%   Seed = cfg.seedFor(imgIdx, typeIdx, levelIdx) (CONVENTIONS muc 4), dung y het
%   run_all.m, nen bank(k).img giong het anh nhieu ma run_all dua vao bo loc.
%   Nguoi phu trach: A3 (Minh Duc)

    if nargin < 3 || isempty(cfg), cfg = struct(); end
    L  = noiseLevels(cfg);
    nz = pick(cfg, 'noise', struct());

    nL       = pick(nz, 'nLevels', 3);
    baseSeed = pick(nz, 'baseSeed', 0);
    typesAll = pick(nz, 'typesAll', {'awgn','saltpepper','speckle','blur','background','periodic','dry'});
    if nargin < 4 || isempty(types)
        types = pick(nz, 'typesV1', {'awgn', 'saltpepper', 'speckle'});
    end
    useSeedFor = isfield(cfg, 'seedFor') && isa(cfg.seedFor, 'function_handle') ...
                 && isnumeric(imgId);

    bank = struct('image', {}, 'type', {}, 'typeIdx', {}, 'levelIdx', {}, ...
                  'level', {}, 'seed', {}, 'img', {});
    for t = 1:numel(types)
        ty = types{t};
        assert(isfield(L, ty), 'genNoisyBank:type', 'Loai nhieu "%s" khong co.', ty);
        typeIdx = find(strcmp(typesAll, ty), 1);
        lv = L.(ty);
        lv = lv(1:min(nL, numel(lv)));
        for j = 1:numel(lv)
            if useSeedFor
                assert(~isempty(typeIdx), 'genNoisyBank:type', ...
                       '"%s" khong nam trong cfg.noise.typesAll.', ty);
                sd = cfg.seedFor(imgId, typeIdx, j);
            else
                sd = noiseSeed(imgId, ty, lv(j), baseSeed);
            end
            bank(end+1) = struct('image', imgId, 'type', ty, ...
                'typeIdx', typeIdx, 'levelIdx', j, 'level', lv(j), 'seed', sd, ...
                'img', addNoise(I, ty, lv(j), sd, typeOpts(nz, ty, j))); %#ok<AGROW>
        end
    end
end

function op = typeOpts(nz, ty, j)
% Tham so phu cho addNoise: giong noiseOpts() trong run_all.m.
    op = struct();
    c  = pick(nz, ty, struct());
    if strcmp(ty, 'blur')
        d = [0.85 0.70 0.55];
        if isfield(c, 'contrast') && numel(c.contrast) >= j
            op.contrast = c.contrast(j);
        else
            op.contrast = d(min(j, numel(d)));
        end
    end
    extra = {'fIn', 'fOut', 'angle', 'fc'};
    for k = 1:numel(extra)
        if isfield(c, extra{k}), op.(extra{k}) = c.(extra{k}); end
    end
end

function v = pick(s, name, default)
    if isstruct(s) && isfield(s, name), v = s.(name); else, v = default; end
end
