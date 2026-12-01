function In = addNoiseAWGN(I, sigma, seed)
% ADDNOISEAWGN  Nhieu Gauss cong, cat ve [0,1] (cho thi nghiem rieng cua A6).
s = rng; rng(seed);
In = min(max(I + sigma * randn(size(I)), 0), 1);
rng(s);
end
