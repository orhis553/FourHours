function fh_horizon_check(cache)
%FH_HORIZON_CHECK Check long-horizon sensitivity on ALL complete homes.
% Only fitting inputs are used to choose the policies and challenging homes.
% Include all homes on calibration. No held-out year enters this diagnostic.
p=fh_config();
file=load(fullfile(cache,'profiles.mat'),'f');
v=fh_read(cache,2011);
assert(isequal(v.home,file.f.home));
keys={'economic','fixed_01','clock_05','clock_08'};
data=zeros(numel(keys),11);
for z=1:numel(keys)
    tmp=load(fullfile(cache,[keys{z} '.mat']),'pol');
    long=tmp.pol;
    p.cycles=8;
    short=fh_fit(file.f,p,long.lambda,long.floor,long.flat);
    diffTable=max(max(abs(short.buy-long.buy),abs(short.hold-long.hold)),abs(short.solar-long.solar));
    affected=max(diffTable,[],1)>1e-6;
    c1=fh_score(v,short,p); c2=fh_score(v,long,p);
    c=logical(v.isClean);
    data(z,:)=[z,sum(affected),sum(affected(c)),max(diffTable(:)),...
        max(short.residual(:,end)),max(long.residual(:,end)),...
        mean(abs(c1(c,3)-c2(c,3))),mean(abs(c1(c,4)-c2(c,4))),...
        max(abs(c1(c,3)-c2(c,3))),max(abs(c1(c,4)-c2(c,4))),mean(c1(c,4))];
    fprintf('%s | %d affected | mean absolute changes %.7g AUD and %.7g Wh\n', ...
        keys{z},sum(affected(c)),data(z,7),data(z,8));
end
dlmwrite(fullfile(cache,'matlab_audit','horizons.csv'),data,'precision','%.13g','delimiter',',');
end
