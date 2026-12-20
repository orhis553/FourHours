function result=fh_feeder(cache)
%FH_FEEDER A second dispatch layer. Virtual aggregation, no power flow model.
p=fh_config();
training=fh_read(cache,2010);
clean=training.isClean;
cap=max(sum(training.net(:,clean),2))/p.dt;
clear training
y=fh_read(cache,2012,find(clean));
q=load(fullfile(cache,'clock_020.mat'),'pol');
policy=q.pol;
assert(isequal(policy.home(clean),y.home));
T=size(y.net,1); H=numel(y.home);
result=zeros(3,7);
for j=1:3
    thresholds=[inf cap 0.8*cap];
    ceiling=thresholds(j);
    E=zeros(T+1,H); E(1,:)=p.capacity;
    amount=zeros(1,H); peak=0; events=0; unavoidable=0; nLimited=0;
    for k=1:T
        i=y.row(k);
        [~,~,C,D]=fh_step(E(k,:),y.net(k,:),policy.buy(i,clean), ...
                         policy.hold(i,clean),policy.solar(i,clean),p);
        [u,alpha,excess]=fh_share(y.net(k,:),C-D,ceiling,p.dt);
        E(k+1,:)=E(k,:)+p.etaC*max(u,0)+min(u,0)/p.etaD;
        g=y.net(k,:)+u;
        demand=sum(g)/p.dt;
        peak=max(peak,demand);
        events=events+(demand>ceiling+1e-7);
        unavoidable=unavoidable+(excess>1e-7);
        nLimited=nLimited+(alpha<1-1e-8);
        amount=amount+max(g,0)*p.price(y.slot(k))+min(g,0)*p.export;
        assert(demand<=ceiling+excess+1e-7);
    end
    assert(min(E(:))>=-1e-8 && max(E(:))<=p.capacity+1e-8);
    amount=amount+(p.capacity-E(end,:))/p.etaC*min(p.price);
    [r,b]=fh_hinge(p.critical*y.loadAC-y.pvAC,p);
    loss=b+p.etaD*max(0,r-E(1:size(r,1),:));
    result(j,:)=[ceiling peak events unavoidable nLimited mean(amount) mean(loss(:))*1000];
    fprintf('Ceiling %.4f kW | peak %.4f kW | %d over | mean %.4f AUD | %.5f Wh\n', ...
             ceiling,peak,events,mean(amount),mean(loss(:))*1000);
end
d=fullfile(cache,'matlab_audit');
if ~isfolder(d), mkdir(d); end
dlmwrite(fullfile(d,'feeder.csv'),result,'precision','%.13g','delimiter',',');
end
