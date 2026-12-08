function seed = noiseSeed(imgId, type, level, baseSeed)
%NOISESEED Seed du phong, xac dinh tu (anh, loai nhieu, muc) bang ham bam djb2.
%   seed = noiseSeed(imgId, type, level)
%   seed = noiseSeed(imgId, type, level, baseSeed)
%   imgId : ten file (char/string) hoac so thu tu anh
%   Chi dung khi KHONG co cfg.seedFor (vd test tren anh tong hop). Trong pipeline
%   dung seed = cfg.seedFor(imgIdx, typeIdx, levelIdx) theo CONVENTIONS muc 4.
%   Nguoi phu trach: A3 (Minh Duc)
    if nargin < 4 || isempty(baseSeed), baseSeed = 0; end
    if isnumeric(imgId)
        name = sprintf('img%d', imgId);
    else
        [~, name] = fileparts(char(imgId));      % bo duong dan va duoi file
    end
    s = sprintf('%d|%s|%s|%.6g', baseSeed, name, lower(char(type)), level);
    h = uint64(5381);
    for k = 1:numel(s)
        h = mod(h * 33 + uint64(s(k)), uint64(2^32 - 1));   % djb2, khong tran
    end
    seed = double(h);
end
