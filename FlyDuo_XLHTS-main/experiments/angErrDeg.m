function e = angErrDeg(a, b, mask)
% ANGERRDEG  Sai so goc trung binh (do) giua hai ban do huong mod pi, trong mat na.
d = abs(mod(a - b + pi/2, pi) - pi/2);
e = mean(d(mask)) * 180 / pi;
end
