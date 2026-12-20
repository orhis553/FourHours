function [trace,audit] = fh_community_reference(c,p)
%FH_COMMUNITY_REFERENCE Vector dispatch with local priority and grid isolation.
n=c.homes; T=size(c.u,1);
A=c.u(:,1:n); B=c.u(:,n+(1:n));
on=c.u(:,2*n+1); offset=2*n+1;
b=c.u(:,offset+(1:n)); h=c.u(:,offset+n+(1:n)); s=c.u(:,offset+2*n+(1:n));
trace=zeros(T,n*6); audit=zeros(T,4); E=c.initial;
for k=1:T
    if on(k)
        d=A(k,:)-B(k,:);
        [~,~,charge,discharge]=fh_step(E,d,b(k,:),h(k,:),s(k,:),p);
        [flow,alpha,over]=fh_share(d,charge-discharge,c.ceiling,p.dt);
        z=E+max(flow,0)*p.etaC+min(flow,0)/p.etaD;
        g=d+flow; loss=zeros(1,n); spill=loss;
        assert(sum(g)/p.dt<=c.ceiling+over+1e-8);
    else
        [loss,ener,~,spill]=fh_island(p.critical*A(k,:)-B(k,:),E,p);
        z=ener(2,:); g=zeros(1,n); alpha=1; over=0;
        flow=max(z-E,0)/p.etaC+min(z-E,0)*p.etaD;
    end
    trace(k,:)=[g loss spill flow z E];
    audit(k,:)=[sum(g)/p.dt alpha over sum(loss)];
    E=z;
end
end
