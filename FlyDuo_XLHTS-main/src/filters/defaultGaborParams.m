function p = defaultGaborParams()
% DEFAULTGABORPARAMS  Tham so mac dinh cho nhanh Gabor.
%   Nguoi phu trach: A6 (Gabor)
%   p = defaultGaborParams()
%   Moi truong co the bi ghi de bang struct 'params' (cfg.filters.gabor)
%   truyen vao filterGabor; truong thieu se lay gia tri o day.
%
% QUY UOC GOC (theo docs/CONVENTIONS.md muc 2):
%   theta = goc cua phuong VUONG GOC voi duong van (huong gradient), do tu
%   truc +x quay ve +y, radian, lay mod pi.
%   He toa do anh: x = cot (sang phai), y = hang (xuong duoi).
%   Toa do xoay: xp = x*cos(theta) + y*sin(theta)  (song cos nam o day).
%   theta = 0: van thang dung ; theta = pi/2: van nam ngang.
%   Neu mot module khac dung quy uoc lech di mot goc a thi dat thetaOffset = a.

p.nTheta      = 16;          % so huong, cach deu trong [0, pi)
p.nFreq       = 9;           % so muc tan so, cach deu
p.freqRange   = cfgFreqRange(); % [fmin fmax] chu ky/pixel, lay tu cfg.freq.range
p.sigmaK      = 5/12;        % sigma = sigmaK / f  (= cfg.filters.gabor.sigmaK)
p.thetaOffset = 0;           % cong them vao theta khi dung kernel
p.gainComp    = true;        % chia dap ung cho do loi cua kernel -> bien do khong phu thuoc f
p.interp      = false;       % true: noi suy tuyen tinh giua 2 huong lan can (chong vet o vuong)
p.sigmaMul    = 1;           % he so nhan sigma (sigma = sigmaMul * sigmaK / f), dung de khao sat
p.outputMode  = 'rescale';   % 'rescale' | 'match' | 'raw' (xem filterGabor)
p.targetMean  = 0.5;         % dung cho 'match' (= cfg.prep.TargetMean)
p.targetStd   = 0.2;         % dung cho 'match' (= cfg.prep.TargetStd)
p.clipPct     = [1 99];      % phan vi cat khi rescale (phan tram)
p.padding     = 'symmetric'; % kieu dem bien cho imfilter
end

function r = cfgFreqRange()
% Dai tan so chung cua nhom: chi khai bao MOT cho trong config/config.m.
if exist('config', 'file') ~= 2
    addpath(fullfile(fileparts(mfilename('fullpath')), '..', '..', 'config'));
end
cfg = config();
r = cfg.freq.range;
end
