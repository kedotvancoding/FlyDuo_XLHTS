function I_enh = combineROI(I, filtered, mask)
% COMBINEROI Preserve original pixels outside the logical fingerprint ROI.
% Usage: I_enh = combineROI(I, filtered, mask)
% I, filtered: finite double HxW; mask: logical HxW.
% I_enh: double HxW; inside ROI filtered, outside ROI original.
% Owner: A5 (Ho Dat).
    if ~isequal(size(I),size(filtered),size(mask)) || ...
            ~isa(I,'double') || ~isa(filtered,'double') || ~islogical(mask) || ...
            any(~isfinite(filtered(:)))
        error('FLYDUO_A5:ROI','Invalid dimensions, types, or filtered values.');
    end
    I_enh = I;
    I_enh(mask) = filtered(mask);
    % run_all clips to [0,1]; baselines also obey this range independently.
    I_enh = min(max(I_enh,0),1);
end
