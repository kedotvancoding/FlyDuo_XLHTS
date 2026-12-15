function cs = loadTuningCase(file, name)
% LOADTUNINGCASE  Doc mot file .mat trong data/tuning. Ten bien khac -> sua o day.
%   Bat buoc: I_clean, mask.  Tuy chon: theta_or, freq_or, theta_est, freq_est.
%   Nguoi phu trach: A6 (Gabor)
S = load(file);
assert(isfield(S, 'I_clean') && isfield(S, 'mask'), 'loadTuningCase: %s thieu I_clean hoac mask', name);
cs.name = name;
cs.I    = double(S.I_clean);
cs.mask = logical(S.mask);
cs.thO  = getOpt(S, 'theta_or',  size(cs.I));
cs.frO  = getOpt(S, 'freq_or',   size(cs.I));
cs.thE  = getOpt(S, 'theta_est', size(cs.I));
cs.frE  = getOpt(S, 'freq_est',  size(cs.I));
assert(isequal(size(cs.mask), size(cs.I)), 'loadTuningCase: mask khac kich thuoc anh (%s)', name);
end

function v = getOpt(S, fn, sz)
v = [];
if isfield(S, fn)
    v = double(S.(fn));
    assert(isequal(size(v), sz), 'loadTuningCase: %s khac kich thuoc anh', fn);
end
end
