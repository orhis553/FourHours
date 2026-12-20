function r = fh_numerics(cache)
%FH_NUMERICS Stratified approximation audit using only fitting and calibration years.
% Select a home near the center of each of 24 fit-year consumption strata.
y=fh_read(cache,2010);
[~,order]=sort(sum(y.loadAC,1));
idx=order(round(0.5+(0.5:23.5)*numel(order)/24));
clear y
y=fh_read(cache,2010,idx);
v=fh_read(cache,2011,idx);
config=[50 11 8;50 11 16;100 11 8;50 23 8;100 23 16];
r=zeros(2*size(config,1),10);
for i=1:size(config,1)
    p=fh_config();
    p.gridN=config(i,1); p.samples=config(i,2); p.cycles=config(i,3);
    f=fh_profiles(y,p);
    for j=1:2
        lam=[0,0.05];
        policy=fh_fit(f,p,lam(j),0);
        a=fh_score(v,policy,p);
        if i==1
            base{j}=a; %#ok<AGROW>
        end
        delta=a-base{j};
        r((i-1)*2+j,:)=[config(i,:) lam(j) mean(a(:,3)) mean(a(:,4)) ...
            mean(abs(delta(:,3))) mean(abs(delta(:,4))) max(policy.residual(:,end)) policy.convexError];
        fprintf('%d intervals, %d scenarios, %d passes, lambda %.3g | %.5f AUD | %.5f Wh\n', ...
                p.gridN,p.samples,p.cycles,lam(j),mean(a(:,3)),mean(a(:,4)));
    end
end
d=fullfile(cache,'matlab_audit');
if ~isfolder(d), mkdir(d); end
dlmwrite(fullfile(d,'numerics.csv'),r,'precision','%.13g','delimiter',',');
dlmwrite(fullfile(d,'numeric_homes.csv'),y.home,'precision','%d','delimiter',',');
end
