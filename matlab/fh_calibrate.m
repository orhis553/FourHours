function fh_calibrate(cache)
%FH_CALIBRATE Match per-home bill allowances using only July 2011--June 2012.
% A threshold interpolation between two adjacent fitted policies is a new
% feasible deterministic controller. Bisection always retains the affordable side.
p = fh_config();
y = fh_read(cache,2011);
H = numel(y.home);
plan = fh_candidates();
A = struct('buy',[],'hold',[],'solar',[]);
fields = fieldnames(A);
for j=1:numel(plan)
    file = fullfile(cache,[plan(j).key '.mat']);
    tmp = load(file,'pol');
    assert(isequal(tmp.pol.home,y.home) && isequal(tmp.pol.p,p));
    for q=1:3
        name = fields{q};
        A.(name)(:,H*(j-1)+(1:H)) = tmp.pol.(name);
    end
end
base = fh_energy_bill(y,p);
tick = tic;
bill = fh_batch_cost(y,p,A);
fprintf('Annual calibration, %d candidates: %.1f seconds.\n',numel(plan),toc(tick));
families = {'fixed','clock','flat'};
budgets = [0.005 0.01 p.budget 0.04 0.08];
J = numel(families)*numel(budgets);
loId = ones(J,H);
hiId = loId;
loPar = zeros(J,H);
hiPar = loPar;
target = loPar;
labels = cell(1,J);
for b=1:numel(budgets)
    for f=1:numel(families)
        j = (b-1)*3+f;
        labels{j} = sprintf('%s_%03d',families{f},round(1000*budgets(b)));
        target(j,:) = bill(1,:)+budgets(b)*max(base,0);
        ix = [1 (1+f):3:numel(plan)];
        if f==1, par = [plan(ix).floor]; else, par = [plan(ix).lambda]; end
        for h=1:H
            k = find(bill(ix,h)>target(j,h),1);
            if isempty(k)
                lo = numel(ix); hi = lo;
            else
                lo = max(1,k-1); hi = k;
            end
            loId(j,h)=ix(lo); hiId(j,h)=ix(hi);
            loPar(j,h)=par(lo); hiPar(j,h)=par(hi);
        end
    end
end
left = struct(); right = struct();
ix = repmat(1:H,J,1);
for q=1:3
    name = fields{q};
    left.(name) = A.(name)(:,reshape((ix+H*(loId-1))',1,[]));
    right.(name) = A.(name)(:,reshape((ix+H*(hiId-1))',1,[]));
end
clear A
a = zeros(J,H); b = ones(J,H);
for iter = 1:8
    mid = 0.5*(a+b);
    current = blend(left,right,mid,fields);
    charged = fh_batch_cost(y,p,current);
    ok = charged<=target+1e-8;
    a(ok)=mid(ok);
    b(~ok)=mid(~ok);
    fprintf('Budget refinement %d, %.1f s elapsed\n',iter,toc(tick));
end
current = blend(left,right,a,fields);
actual = fh_batch_cost(y,p,current);
assert(max(actual(:)-target(:))<1e-6);
for j=1:J
    pol = struct();
    for q=1:3
        name = fields{q};
        pol.(name) = current.(name)(:,H*(j-1)+(1:H));
    end
    pol.key = labels{j};
    pol.home = y.home;
    pol.p = p;
    pol.alpha = a(j,:);
    pol.low = loPar(j,:);
    pol.high = hiPar(j,:);
    pol.calCost = actual(j,:);
    pol.calTarget = target(j,:);
    pol.calBase = bill(1,:);
    pol.calPV = base;
    pol.calCapped = loId(j,:)==hiId(j,:);
    fh_save(fullfile(cache,[labels{j} '.mat']),'pol',pol);
    use = y.isClean;
    fprintf('%s: mean %.3f AUD, target %.3f, %d endpoint cases\n', ...
             pol.key,mean(actual(j,use)),mean(target(j,use)),sum(pol.calCapped(use)));
end
audit = struct('candidateCost',bill,'pvOnly',base,'home',y.home,'target',target, ...
               'realized',actual,'labels',{labels},'blend',a,'lo',loPar,'hi',hiPar);
fh_save(fullfile(cache,'calibration.mat'),'audit',audit);
end

function pol = blend(left,right,alpha,fields)
w = reshape(alpha',1,[]);
for i=1:numel(fields)
    name = fields{i};
    pol.(name) = (1-w).*left.(name)+w.*right.(name);
end
end
