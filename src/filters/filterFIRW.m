function I_enh = filterFIRW(I, mask, theta, freq, params)
% FILTERFIRW Oriented 2-D FIR-window ridge enhancement (A5 Ho Dat).
% I_enh = filterFIRW(I,mask,theta,freq,params)
% Inputs: I double HxW [0,1]; mask logical HxW; theta double HxW
% gradient angle [0,pi); freq double HxW cycles/pixel; params scalar struct.
% Required: window, N (odd taps), nTheta, bpRel, lpCut.
% Optional: blend in [0,1] (1 = full FIR; smaller = preserve ridge detail),
%           dcGain in [0,1] (0 = strict zero-DC BP; 0.5 = shelf-BP preserving
%           local ridge mean while attenuating background drift; 1 = aniso LP),
%           freqCenters increasing vector in (0,0.5),
%           minResponse positive safety floor, roiErode nonnegative pixels.
% Output: finite double HxW [0,1]; outside mask identical to input.
% The bank has nTheta orientations, theta is PERPENDICULAR to the ridges.
% Parameters are owned by cfg.filters.firw in config/config.m.
    if ~isstruct(params) || ~isscalar(params)
        error('A5:FIRW:Params','params must be scalar struct');
    end
    validateImageMask(I,mask,theta,freq,params);
    required={'window','N','nTheta','bpRel','lpCut'};
    for k=1:numel(required)
        if ~isfield(params,required{k}) || isempty(params.(required{k}))
            error('A5:FIRW:Params','Missing params.%s',required{k});
        end
    end
    N=params.N; T=params.nTheta; rel=params.bpRel; lp=params.lpCut;
    win=lower(char(params.window));
    assert(isnumeric(N) && isscalar(N) && isfinite(N) && N>=3 && mod(N,2)==1,'A5:FIRW: N must be odd >=3');
    assert(isnumeric(T) && isscalar(T) && isfinite(T) && T>=1 && mod(T,1)==0,'A5:FIRW: nTheta must be integer');
    assert(isnumeric(rel) && isscalar(rel) && isfinite(rel) && rel>0 && rel<2,'A5:FIRW: invalid bpRel');
    assert(isnumeric(lp) && isscalar(lp) && isfinite(lp) && lp>0 && lp<0.5,'A5:FIRW: invalid lpCut');
    assert(any(strcmp(win,{'rect','bartlett','hann','hamming','blackman'})),'A5:FIRW: invalid window');
    blend=1;  % Backward-compatible behavior; A1 should explicitly set cfg.filters.firw.blend.
    if isfield(params,'blend'), blend=params.blend; end
    assert(isnumeric(blend) && isscalar(blend) && isfinite(blend) && blend>=0 && blend<=1,'A5:FIRW: blend in [0,1]');
    dcGain=0.5;
    if isfield(params,'dcGain') && ~isempty(params.dcGain), dcGain=params.dcGain; end
    assert(isnumeric(dcGain) && isscalar(dcGain) && isfinite(dcGain) && dcGain>=0 && dcGain<=1,'A5:FIRW: dcGain in [0,1]');
    minResp=1e-3; % Numerical guard, not an enhancement hyperparameter.
    if isfield(params,'minResponse'), minResp=params.minResponse; end
    assert(isscalar(minResp) && isfinite(minResp) && minResp>0,'A5:FIRW: bad minResponse');
    erodePx=0;
    if isfield(params,'roiErode'), erodePx=params.roiErode; end
    assert(isscalar(erodePx) && isfinite(erodePx) && erodePx>=0 && mod(erodePx,1)==0,'A5:FIRW: bad roiErode');
    I_enh=I;
    if ~any(mask(:)) || blend==0, return; end
    roiFreq=freq(mask);
    assert(all(roiFreq>0 & roiFreq<0.5),'A5:FIRW: ROI frequency must lie in (0,0.5)');
    if isfield(params,'freqCenters') && ~isempty(params.freqCenters)
        centers=params.freqCenters(:).';
    else
        centers=median(roiFreq); % Retains the original one-band behavior.
    end
    assert(isnumeric(centers) && isreal(centers) && all(isfinite(centers)) && ...
        all(centers>0 & centers<0.5) && all(diff(centers)>0),'A5:FIRW: invalid freqCenters');
    assert(all(centers.*(1+rel/2)<0.5),'A5:FIRW: upper cutoff reaches Nyquist');
    dirBins=mod(round(theta*T/pi),T)+1;
    fBins=ones(size(I));
    if numel(centers)>1
        best=inf(size(I));
        for j=1:numel(centers)
            d=abs(freq-centers(j)); selected=d<best;
            fBins(selected)=j; best(selected)=d(selected);
        end
    end
    valid=mask;
    if erodePx>0
        valid=mask & (bwdist(~mask)>erodePx);
    end
    % Mirror-fill the background for convolution. This avoids background
    % bleeding into near-ROI pixels; output outside ROI remains unchanged.
    J=I;
    if any(~mask(:))
        [~,nearest]=bwdist(mask);
        J(~mask)=I(nearest(~mask));
    end
    [X,Y]=meshgrid(-(N-1)/2:(N-1)/2);
    for j=1:numel(centers)
        f0=centers(j); f1=f0*(1-rel/2); f2=f0*(1+rel/2);
        for t=1:T
            selected=valid & dirBins==t & fBins==j;
            if ~any(selected(:)), continue; end
            angle=(t-1)*pi/T;
            xp=X*cos(angle)+Y*sin(angle);
            yp=-X*sin(angle)+Y*cos(angle);
            bp=2*f2*sinc(2*f2*xp)-(1-dcGain)*2*f1*sinc(2*f1*xp);
            low=2*lp*sinc(2*lp*yp);
            w=a5win(xp,(N-1)/2,win).*a5win(yp,(N-1)/2,win);
            K=bp.*low.*w;
            if dcGain==0
                supp=w>0;
                if any(supp(:))
                    K(supp)=K(supp)-mean(K(supp)); % Zero-DC within rotated window support.
                end
            end
            carrier=cos(2*pi*f0*xp);
            response=sum(K(:).*carrier(:));
            % If an extremely short kernel cannot represent the requested
            % frequency, skip this bin rather than magnify numerical noise.
            if ~isfinite(response) || abs(response)<minResp, continue; end
            K=K/response;
            enhanced=imfilter(J-0.5,K,'symmetric','same','conv')+0.5;
            I_enh(selected)=(1-blend)*I(selected)+blend*enhanced(selected);
        end
    end
    I_enh=min(max(I_enh,0),1);
end

function w=a5win(z,r,kind)
% Window evaluated on rotated kernel axis; independent of MATLAB toolboxes.
    t=abs(z)/r; inside=t<=1; w=zeros(size(t));
    switch kind
        case 'rect', w(inside)=1;
        case 'bartlett', w(inside)=1-t(inside);
        case 'hann', w(inside)=0.5+0.5*cos(pi*t(inside));
        case 'hamming', w(inside)=0.54+0.46*cos(pi*t(inside));
        case 'blackman', w(inside)=0.42+0.5*cos(pi*t(inside))+0.08*cos(2*pi*t(inside));
    end
end
