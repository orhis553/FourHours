function [u,e0,meta] = fh_fixture(p)
%FH_FIXTURE Deterministic, redistributable example for a two-day replay.
% Fit a policy to an artificial calendar and use a new pair of cloudy days.
% Columns of u: load kWh, PV kWh, grid available, buy / hold / solar kWh DC.
if nargin==0, p=fh_config(); end
s.year=2010; s.home=1;
t=(0:365*48-1)';
[s.row,~,~]=fh_calendar(numel(t));
[s.loadAC,s.pvAC]=profiles(t);
s.net=s.loadAC-s.pvAC;
f=fh_profiles(s,p);
policy=fh_fit(f,p,0.05,0);
economic=fh_fit(f,p,0,0);
k=(0:95)';
[loadAC,pvAC]=profiles(k+401*48);
pvAC=pvAC.*(1-0.84*exp(-((k-26)/8).^2));
loadAC=loadAC+0.11*(k>=33 & k<=44);
row=1+mod(k,48);
online=ones(size(k)); online(40:47)=0;
u=[loadAC,pvAC,online,policy.buy(row),policy.hold(row),policy.solar(row)];
e0=2.20;
meta.economic=[loadAC,pvAC,online,economic.buy(row),economic.hold(row),economic.solar(row)];
meta.description='Synthetic commissioning trace. Failure starts at 19:30 on day one.';
end

function [d,pv]=profiles(k)
day=floor(k/48); hour=mod(k,48)/2;
d=0.115+0.028*cos(0.45*k).^2+0.19*exp(-((hour-7.5)/1.4).^2) ...
   +(0.48+0.18*cos(day*0.94)).*exp(-((hour-18.4)/2.5).^2)+0.15*(mod(k*13,97)<10);
sun=max(0,sin(pi*(hour-6)/12));
pv=1.03*sun.^1.7.*(0.74+0.18*sin(day*1.73)+0.08*cos(k*0.49));
end
