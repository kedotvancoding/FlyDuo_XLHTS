function seed = noiseSeed(imgName, type, level, baseSeed)
%NOISESEED Seed xac dinh tu (anh, loai nhieu, muc nhieu).
%   seed = noiseSeed(imgName, type, level)
%   seed = noiseSeed(imgName, type, level, baseSeed)  % baseSeed lay tu cfg.noise.baseSeed
    if nargin < 4 || isempty(baseSeed), baseSeed = 0; end
    [~, name] = fileparts(char(imgName));          % bo duong dan va duoi file
    s = sprintf('%d|%s|%s|%.6g', baseSeed, name, lower(char(type)), level);
    h = uint64(5381);
    for k = 1:numel(s)
        h = mod(h * 33 + uint64(s(k)), uint64(2^32 - 1));   % djb2
    end
    seed = double(h);
end
