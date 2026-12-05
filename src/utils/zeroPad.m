function [Ip, info] = zeroPad(I, padSize)
% ZEROPAD  Thêm viền 0 quanh ảnh (ảnh gốc đặt ở góc trên-trái) để lọc miền tần số không bị wrap-around.

    I = double(I);
    [H, W] = size(I);
 
    if nargin < 2 || isempty(padSize)
        P = 2*H;  Q = 2*W;
    elseif isscalar(padSize)
        P = padSize;  Q = padSize;
    else
        P = padSize(1);  Q = padSize(2);
    end
    assert(P >= H && Q >= W, 'zeroPad: padSize phải >= kích thước ảnh gốc');
 
    Ip = zeros(P, Q);
    Ip(1:H, 1:W) = I;
 
    info.rows = 1:H;
    info.cols = 1:W;
    info.H = H;  info.W = W;
    info.P = P;  info.Q = Q;
end
