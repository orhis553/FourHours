function receipt = test_fourhours(out)
%TEST_FOURHOURS Model-specific oracles, seeded properties and fault detection.
% All checks run in MATLAB or GNU Octave without add-on packages.
if nargin<1, out=''; end
p = fh_config();
root = fileparts(fileparts(mfilename('fullpath')));
cases = jsondecode(fileread(fullfile(root,'ai','cases.json')));
names = {'netting','lossless','infinite_power','infinite_storage','wrong_eta','short_window'};
detected = false(numel(cases),numel(names));
for k=1:numel(cases)
    c = cases(k);
    d = c.net(:);
    assert(numel(d)==p.steps && c.initial>=0 && c.initial<=p.capacity);
    [loss,e,l,spill] = fh_island(d,c.initial,p);
    [r,b] = fh_hinge(d,p);
    assert(abs(loss-c.loss)<1e-10 && abs(loss-b-p.etaD*max(0,r-c.initial))<1e-10);
    assert(all(e>=-1e-10 & e<=p.capacity+1e-10));
    flows = diff(e);
    residual = d + max(0,flows)/p.etaC + min(0,flows)*p.etaD - l + spill;
    assert(max(abs(residual))<1e-10);
    % Mutation testing: each altered rule is run on the same hand-solved cases.
    m = zeros(1,numel(names));
    m(1)=max(0,sum(d)-p.etaD*c.initial);
    v=p; v.etaC=1; v.etaD=1; m(2)=fh_island(d,c.initial,v);
    v=p; v.power=1e4; m(3)=fh_island(d,c.initial,v);
    v=p; v.capacity=1e4; m(4)=fh_island(d,c.initial,v);
    v=p; v.etaD=1/p.etaD; m(5)=fh_island(d,c.initial,v);
    m(6)=fh_island(d(1:end-1),c.initial,p);
    detected(k,:)=abs(m-c.loss)>1e-9;
end
assert(all(any(detected,1)), 'A seeded fault escaped the adversarial cases.');
rng(20261220,'twister');
N=4096;
err=0; balance=0; tested=0;
for steps=[1 4 8 16 24]
    pp=p; pp.steps=steps;
    for scale=[0.35 1.0 1.8]
        pp.capacity=scale*p.capacity;
        pp.power=(0.4+scale)*p.power;
        pp.etaC=0.82+0.15*rand(); pp.etaD=0.84+0.15*rand();
        d=4*rand(steps,N)-1.8;
        [r,b]=fh_hinge(d,pp);
        for x=[0 0.37 1]
            initial=pp.capacity*x*ones(1,N);
            [total,e,l,spill]=fh_island(d,initial,pp);
            err=max(err,max(abs(total-b-pp.etaD*max(0,r-initial))));
            de=diff(e,1,1);
            eq=d+max(0,de)/pp.etaC+min(0,de)*pp.etaD-l+spill;
            balance=max(balance,max(abs(eq(:))));
            assert(all(e(:)>=-1e-9 & e(:)<=pp.capacity+1e-9));
            tested=tested+N;
        end
    end
end
assert(err<1e-9 && balance<1e-9);
% The three thresholds must minimize each realized one-step Bellman problem.
% Enumerate grid breakpoints plus off-grid bounds, net-zero and idle breakpoints.
optError=0;
for j=1:400
    x=linspace(0,p.capacity,51)';
    dc=sort(-rand(50,1)*0.8);
    V=[0; cumsum(dc*0.1)];
    price=p.price(randi(48)); net=4*rand()-1.5; E=p.capacity*rand();
    slope=[price/p.etaC price*p.etaD p.export/p.etaC];
    [~,idx]=min(V+x*slope,[],1);
    [y,g]=fh_step(E,net,x(idx(1)),x(idx(2)),x(idx(3)),p);
    left=max(0,E-min(max(0,net),p.dt*p.power)/p.etaD);
    right=min(p.capacity,E+p.dt*p.power*p.etaC);
    z=unique(min(right,max(left,[x;E;E+p.etaC*max(-net,0);left;right])));
    grid=net+max(z-E,0)/p.etaC-min(max(E-z,0)*p.etaD,max(net,0));
    test=price*max(g,0)+p.export*min(g,0)+interp1(x,V,y);
    costs=price*max(grid,0)+p.export*min(grid,0)+interp1(x,V,z);
    optError=max(optError,abs(test-min(costs)));
    assert(y>=left-1e-9 && y<=right+1e-9);
end
assert(optError<1e-8);
% Compressed historical risk must agree with the raw mean at the grid knots.
s=struct(); s.year=2010; s.home=[11 12]; s.loadAC=rand(17520,2);
s.pvAC=max(0,rand(17520,2)-0.38); s.net=s.loadAC-s.pvAC;
[s.row,~,~]=fh_calendar(17520);
small=p; small.samples=3; small.gridN=10; small.cycles=2;
f=fh_profiles(s,small);
rr=fh_hinge(s.loadAC*small.critical-s.pvAC,small);
riskError=0;
for t=[1 34 48 49 126 191 192]
    ix=find(s.row(1:size(rr,1))==t);
    for j=1:numel(f.x)
        ref=mean(max(0,rr(ix,:)-f.x(j)),1)*small.etaD;
        riskError=max(riskError,max(abs(f.hinge(j,:,t)-ref)));
    end
end
assert(riskError<1e-9);
pp=fh_fit(f,small,0.025,0);
assert(all(pp.hold(:)>=pp.buy(:) & pp.hold(:)<=pp.solar(:)));
receipt=struct('cases',numel(cases),'faults',sum(any(detected,1)), ...
    'trajectories',tested,'maxLossErrorKWh',err,'maxBalanceErrorKWh',balance, ...
    'bellmanChecks',400,'maxBellmanGapAUD',optError,'maxRiskErrorKWh',riskError);
disp(receipt);
if ~isempty(out)
    if ~isfolder(out), mkdir(out); end
    fid=fopen(fullfile(out,'fault_matrix.csv'),'w');
    assert(fid>=0); fprintf(fid,'case,%s\n',strjoin(names,','));
    for k=1:numel(cases)
        fprintf(fid,'%s',cases(k).id);
        fprintf(fid,',%d',detected(k,:)); fprintf(fid,'\n');
    end
    fclose(fid);
    fid=fopen(fullfile(out,'properties.json'),'w'); assert(fid>=0);
    fprintf(fid,'%s\n',jsonencode(receipt)); fclose(fid);
end
end
