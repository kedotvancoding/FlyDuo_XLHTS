function c = noiseChecksum(img)
%NOISECHECKSUM Checksum xac dinh cua anh (luong tu ve 8 bit) de kiem tra tai lap.
%   c = noiseChecksum(img)   % so thuc; cung anh -> cung c
%   Nguoi phu trach: A3 (Minh Duc)
    q = uint8(round(min(max(double(img(:)), 0), 1) * 255));
    w = double(mod((1:numel(q))', 251) + 1);
    c = sum(double(q) .* w);
end
