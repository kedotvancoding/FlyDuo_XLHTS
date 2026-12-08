function T = genNoiseSet(files, loadFn, cfg, types, manifestPath)
%GENNOISESET Sinh nhieu cho danh sach anh (luoi chinh / tap test), ghi manifest seed.
%   T = genNoiseSet(files, loadFn, cfg, types)
%   T = genNoiseSet(files, loadFn, cfg, types, manifestPath)
%
%   files        : cell ten file theo THU TU trong file danh sach (imgIdx = vi tri)
%   loadFn       : @(fileName) -> anh sach double [0,1] (nen dung prepImage cua A2)
%   types        : cell loai nhieu, vd cfg.noise.typesGrid hoac cfg.noise.typesAll
%   manifestPath : (tuy chon) CSV ghi image, imgIdx, type, typeIdx, levelIdx, level, seed, checksum
%   Khong luu anh nhieu: cung (imgIdx, typeIdx, levelIdx, baseSeed) luon sinh lai dung y het;
%   checksum trong manifest de doi chieu khi chay lai.
%   Nguoi phu trach: A3 (Minh Duc)
    rows = {};
    for i = 1:numel(files)
        I    = loadFn(files{i});
        bank = genNoisyBank(I, i, cfg, types);
        for k = 1:numel(bank)
            rows(end+1, :) = {files{i}, i, bank(k).type, bank(k).typeIdx, ...
                bank(k).levelIdx, bank(k).level, bank(k).seed, ...
                noiseChecksum(bank(k).img)}; %#ok<AGROW>
        end
    end
    T = cell2table(rows, 'VariableNames', ...
        {'image', 'imgIdx', 'type', 'typeIdx', 'levelIdx', 'level', 'seed', 'checksum'});
    if nargin >= 5 && ~isempty(manifestPath)
        writetable(T, manifestPath);
    end
end
