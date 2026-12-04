# A5 - huong dan ghep config (KHONG ghi de config.m cua A1)

De A1 them cac fields vao `config/config.m` cua nhom, sau do chot 4 baseline:

```matlab
% Vi du DE XUAT cho A1 duyet, KHONG phai config chinh thuc:
cfg.filters.mean3.kernelSize = 3;
cfg.filters.mean5.kernelSize = 5;
cfg.filters.gauss.kernelSize = 5;
cfg.filters.gauss.sigma = 1;
cfg.filters.median.kernelSize = 3;
cfg.filters.wiener.kernelSize = 5;
cfg.filters.wiener.noiseVariance = [];
% Pass cfg.freq.range into each filter's params.freqRange if validation desired.
% Values MUST be tuned/frozen by team, not silently copied to FINAL.

% FIR design experiment settings, also for A1 to approve:
cfg.filters.firWindow.f1 = 0.08;
cfg.filters.firWindow.f2 = 0.20;
cfg.filters.firWindow.N = [9 15 21 31];
cfg.filters.firWindow.windows = {'rect','bartlett','hann','hamming','blackman'};
```

Usage in team pipeline:

```matlab
I3 = filterMean(I,mask,theta,freq,cfg.filters.mean3);
I5 = filterMean(I,mask,theta,freq,cfg.filters.mean5);
h = designBP(cfg.filters.firWindow.f1, cfg.filters.firWindow.f2, ...
             cfg.filters.firWindow.N(4), cfg.filters.firWindow.windows{4});
```

Important: Team config's actual keys and filterMap entries must be confirmed with A1. Do not overwrite other people's config.m or run_all.m. Baseline functions are ROI-preserving, not fingerprint-directional. FIR window design is 1D only at this milestone.
