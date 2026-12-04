% DEMO_FILTERCOMPARISON_A5 Demonstrate A5 filters + five FIR windows.
% Usage from any current folder: run('path/to/tests/demo_filterComparison_A5.m')
% Demo fixture only; production uses cfg from team's config/config.m.
% Owner: A5 (Ho Dat). Requires Image Processing and Signal Processing.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'src','filters'));
[X,Y]=meshgrid(1:160,1:160);
clean=0.5+0.34*cos(2*pi*0.12*X+0.13*sin(Y/18));
clean=min(max(clean,0),1);
rng(123,'twister'); % Demo-only seed; official experiments use cfg.seedFor.
I=min(max(clean+0.08*randn(size(clean)),0),1);
mask=true(size(I)); theta=zeros(size(I)); freq=0.12*ones(size(I));
P3=struct('kernelSize',3); P5=struct('kernelSize',5);
PG=struct('kernelSize',5,'sigma',1);
PW=struct('kernelSize',5,'noiseVariance',[]);
names={'Noisy','Mean 3x3','Mean 5x5','Gaussian','Median','Wiener'};
out={I,filterMean(I,mask,theta,freq,P3),filterMean(I,mask,theta,freq,P5),...
     filterGauss(I,mask,theta,freq,PG),filterMedian(I,mask,theta,freq,P3),...
     filterWiener(I,mask,theta,freq,PW)};
figure('Name','A5 baseline demonstration');
for k=1:numel(out)
    subplot(2,3,k); imshow(out{k},[]); title(names{k});
end
windows={'rect','bartlett','hann','hamming','blackman'};
Ns=[9 15 21 31];
f1=0.08; f2=0.20;
for j=1:numel(Ns)
    figure('Name',sprintf('FIR bandpass N=%d',Ns(j))); hold on;
    for k=1:numel(windows)
        h=designBP(f1,f2,Ns(j),windows{k});
        [H,f]=freqz(h,1,2048,1);  % normalized sampling rate: cycles/sample
        plot(f,20*log10(max(abs(H),eps)),'DisplayName',windows{k});
    end
    grid on; xlabel('Frequency (cycles/sample)'); ylabel('Magnitude (dB)');
    title(sprintf('FIR bandpass: N=%d',Ns(j)));
    xline(f1,'--'); xline(f2,'--'); legend('Location','best');
    hold off;
end
fprintf('PASS demo_filterComparison_A5: six images and four freqz figures.\n');
