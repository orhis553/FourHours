function trace=fh_reference(u,e0,p)
%FH_REFERENCE Closed-loop MATLAB reference. Columns are DC start/end, signed
% AC charge, signed grid import, unmet critical energy, and curtailed solar.
assert(size(u,2)==6 && all(u(:,3)==0 | u(:,3)==1));
assert(all(u(:,4)>=0 & u(:,4)<=u(:,5) & u(:,5)<=u(:,6) & u(:,6)<=p.capacity));
E=e0;
trace=zeros(size(u,1),6);
for i=1:size(u,1)
    loadAC=u(i,1); solar=u(i,2);
    if u(i,3)==1
        [z,g,c,d]=fh_step(E,loadAC-solar,u(i,4),u(i,5),u(i,6),p);
        trace(i,:)=[E z c-d g 0 0];
    else
        deficit=p.critical*loadAC-solar;
        [loss,e,~,spill]=fh_island(deficit,E,p);
        z=e(2);
        flow=max(z-E,0)/p.etaC+min(z-E,0)*p.etaD;
        trace(i,:)=[E z flow 0 loss spill];
    end
    E=z;
end
end
