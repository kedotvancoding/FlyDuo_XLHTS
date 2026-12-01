function Ip = zeroPad(I, P, Q)

    I = im2double(I);
    [M, N] = size(I);

    if nargin < 3
        P = 2*M;
        Q = 2*N;
    end
    assert(P >= M && Q >= N, 'P, Q phai >= kich thuoc anh goc');

    Ip = zeros(P, Q);
    Ip(1:M, 1:N) = I;
end
