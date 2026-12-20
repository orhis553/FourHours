function test_pipeline(out)
%TEST_PIPELINE Exercise every stage on two generated calendar histories.
% This is an integration fixture. The meter study reads separate local inputs.
if nargin<1, out=fullfile(pwd,'build'); end
cache=tempname;
mkdir(cache);
for y=2010:2012
    n=48*(365+(y==2011));
    t=(0:n-1)';
    day=floor(t/48)+(y-2010)*365;
    h=mod(t,48)/2;
    am=0.23*exp(-((h-7.5)/1.2).^2);
    eve=exp(-((h-18.75)/2.22).^2);
    loadAC=[0.17+am+eve.*(0.62+0.16*cos(day*.83)), ...
            0.27+0.5*am+eve.*(0.92+0.15*sin(day*1.61))];
    sun=max(0,sin(pi*(h-6)/12)).^1.7;
    pvAC=[sun.*(0.88+0.15*sin(day*.63)),sun.*(0.42+0.17*cos(day*.75))];
    home=[1 2]; isClean=logical([1 1]); isActual=true(n/48,2); year=y; %#ok<NASGU>
    save(fullfile(cache,sprintf('year_%d.mat',y)), ...
        'loadAC','pvAC','home','isClean','isActual','year','-v7');
end
fh_bank(cache);
fh_calibrate(cache);
fh_audit(cache,fullfile(cache,'matlab_audit'));
learned=load(fullfile(cache,'clock_020.mat'),'pol');
pol=learned.pol;
assert(all(pol.calCost<=pol.calTarget+1e-6));
v=fh_read(cache,2012);
a=fh_replay(v,pol,fh_config(),true);
assert(isequal(size(a.energy),[17521,2]));
r=load(fullfile(cache,'matlab_audit','clock_020.csv'));
assert(all(abs(r(:,3)-a.bill')<1e-7));
assert(all(isfinite(r(:))) && all(r(:,4)>=0) && all(r(:,5)<=100));
result=struct('data','synthetic','homes',2,'candidatePolicies',numel(fh_candidates()), ...
    'years',[2010 2011 2012],'heldOutSteps',17520,'maxBalanceErrorKWh',a.maxResidual, ...
    'maxBudgetExcessAUD',max(0,max(pol.calCost-pol.calTarget)));
if ~isfolder(out), mkdir(out); end
fid=fopen(fullfile(out,'pipeline.json'),'w'); assert(fid>=0);
fprintf(fid,'%s\n',jsonencode(result)); fclose(fid);
disp(result);
% Only remove the unique test workspace created in this call.
assert(isfolder(cache) && isfile(fullfile(cache,'calibration.mat')));
rmdir(cache,'s');
end
