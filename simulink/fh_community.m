function c = fh_community(u)
%FH_COMMUNITY Eight synthetic households sharing a transformer. No historical data.
if nargin==0, u=fh_fixture(); end
N=8;
k=(0:size(u,1)-1)';
d=u(:,1).*(0.82+0.05*(1:N)) + 0.045*(1+cos(0.6*k+(1:N)));
pv=u(:,2).*(0.52+0.115*(1:N));
b=min(5,u(:,4).*linspace(0.87,1.12,N));
h=min(5,u(:,5).*linspace(0.87,1.12,N));
s=min(5,u(:,6).*linspace(0.87,1.12,N));
c=struct('homes',N,'ceiling',11,'u',[d pv u(:,3) b h s], ...
    'initial',linspace(0.55,2.3,N),'name','shared_limit');
end
