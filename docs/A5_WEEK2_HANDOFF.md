# A5 – Week 2 handoff (Ho Dat)

## Scope

1. `src/filters/filterFIRW.m`: orientation-aware **2D FIR window** enhancement filter, 16 direction bins as in A1's `cfg.filters.firw.nTheta=16`. Kernel: `K(x,y) = h_bp(xp) h_lp(yp)`, where `xp=X*cos(theta)+Y*sin(theta)` is **gradient** / across-ridge direction, `yp=-X*sin(theta)+Y*cos(theta)` is along-ridge. Windowed-sinc BP and LP, DC removal, unity response at center frequency. Outside ROI keep original pixels.
2. `src/filters/designBP.m`: **1D FIR bandpass**, signature `h=designBP(f1,f2,N,win)` matches `docs/CONVENTIONS.md`; unchanged from the user-supplied, convention-compliant version. `N` is **number of taps**, not order; valid odd integers >=3. Tested sweep `[9,15,21,31]`, five windows `rect/bartlett/hann/hamming/blackman`.
3. Two independent test scripts under `tests/`.

## Integration with existing config

The GitHub `config/config.m` (checked 2026-12-04) already provides:

```matlab
cfg.filters.firw = struct('window','hamming','N',21,'nTheta',16, ...
                          'bpRel',0.4,'lpCut',0.05);
```

This is accepted as-is. **Do not overwrite A1's `config.m` or `run_all.m`.** The current default uses **one frequency bin** at the median frequency within ROI. The filter still reads `freq` and validates positive ROI frequencies. For local frequency adaptation add optional `freqCenters` (e.g. 9 centers across `cfg.freq.range`) into `cfg.filters.firw` **after A1 approves**:

```matlab
cfg.filters.firw.freqCenters = linspace(cfg.freq.range(1), ...
                                         cfg.freq.range(2),9);
```

This forms 16 x 9 frequency-orientation kernels. `freqCenters` is optional and is *not* a requirement from A5's week-2 assignment. The function uses nearest orientation bin and nearest frequency center. With 1 center it represents global median frequency instead of true spatial-frequency adaptation, which is a stated limitation.

`N` must be odd. `N=9,15,21,31` all satisfy this; `N=21` is already present in config. N sizes have different effective bandwidth and spatial cost. Unlike 1D `freqz`, use `freqz2(K)` to inspect a specific 2D kernel if exporting the kernel for response visualization later; current tests validate outputs, not an exhaustive 2D frequency-response study.

## Test commands

Place files into the repository at their relative paths, then in MATLAB:

```matlab
run('FULL_PATH_TO_REPO/tests/test_designBP_A5_week2.m')
run('FULL_PATH_TO_REPO/tests/test_filterFIRW_A5.m')
```

The scripts report PASS or raise an error. The current execution environment does **not** have MATLAB; PASS has not been claimed. After tests pass, A1 may try `run_all('M2')` using the real pipeline data.

## Important implementation decisions / limitations

- FIR-W is a spatial 2D real FIR filter with **rotated sampled continuous windowed-sinc kernels**. `designBP` remains a separate *1D* demonstration. They share the window method, but the 2D implementation does not call `designBP` because rotated coordinate `xp` is generally non-integer.
- Output is `0.5 + conv2(I-0.5, K)` per selected map bin, clipped to `[0,1]`; this assumes a baseline around midgray (as in normalized images). A1 should tune/test its perceptual effect; it is not an M2 result or a verified PSNR/SSIM improvement.
- At N=9 and extremely narrow lowpass settings, the bandpass gain may be ill-conditioned; function fails loudly if center-frequency gain is nearly zero.
- No real-data performance, `freqz2` plots, or MATLAB execution claimed. These must be measured and added by the team.
