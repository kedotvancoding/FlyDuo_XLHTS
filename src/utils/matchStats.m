function J = matchStats(Ie, mask, targetMean, targetStd)
% MATCHSTATS  Dua anh sau loc ve cung trung binh/do lech chuan trong ROI.
%   J = matchStats(Ie, mask, targetMean, targetStd)
v = Ie(mask);
if isempty(v) || std(v, 1) < 1e-6
    J = Ie;
    return
end
J = (Ie - mean(v)) / std(v, 1) * targetStd + targetMean;
J = min(max(J, 0), 1);
end