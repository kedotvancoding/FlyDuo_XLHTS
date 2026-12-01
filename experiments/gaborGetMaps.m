function [th, fr, ok] = gaborGetMaps(cs, In, src, estFun, thetaShift, fMid)
% GABORGETMAPS  Lay ban do (theta, freq) cho thi nghiem Gabor.
%   src = 1: oracle (cs.thO, cs.frO) ;  src = 2: uoc luong
%   Thu tu uoc luong: estFun(In, mask) -> theta_est trong .mat -> uoc luong Sobel noi bo.
%   Tan so uoc luong: estFun -> freq_est -> freq_or -> hang so fMid.
%   Nguoi phu trach: A6 (Gabor)
ok = true;  th = [];  fr = [];
if src == 1
    if isempty(cs.thO) || isempty(cs.frO), ok = false; return; end
    th = cs.thO;  fr = cs.frO;
    return
end
if ~isempty(estFun)
    [th, fr] = estFun(In, cs.mask);
    th = mod(th + thetaShift, pi);
else
    if ~isempty(cs.thE)
        th = cs.thE;
    else
        th = estOrientSobel(In);
    end
    th = mod(th + thetaShift, pi);
    if ~isempty(cs.frE)
        fr = cs.frE;
    elseif ~isempty(cs.frO)
        fr = cs.frO;
    else
        fr = fMid * ones(size(In));
    end
end
end
