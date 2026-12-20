function f = fh_profiles(y,p)
%FH_PROFILES Fit 48 clock slots x 4 calendar quarters, one law per household.
% The out-of-time benchmark passes the first year only. No test-year forecasts.
assert(y.year==2010,'Training requires July 2010 to June 2011.');
h = size(y.net,2);
[r,~] = fh_hinge(p.critical*y.loadAC-y.pvAC,p);
f.home = y.home;
f.x = linspace(0,p.capacity,p.gridN+1)';
f.net = zeros(1,h,p.samples,192);
f.hinge = zeros(p.gridN+1,h,192);
f.count = zeros(192,1);
f.netMean = zeros(192,h);
f.loadMean = zeros(192,h);
f.pvMean = zeros(192,h);
for t = 1:192
    rows = find(y.row==t);
    a = sort(y.net(rows,:),1);
    ix = ceil(((1:p.samples)-0.5)*size(a,1)/p.samples);
    f.net(1,:,:,t) = reshape(a(ix,:)',1,h,p.samples);
    f.netMean(t,:) = mean(a,1);
    f.pvMean(t,:) = mean(y.pvAC(rows,:),1);
    f.loadMean(t,:) = mean(y.loadAC(rows,:),1);
    % Each empirical risk curve is the mean of exact, sample-level hinges.
    % The full-charge loss is independent of the control action and drops out.
    rows = rows(rows<=size(r,1));
    f.count(t) = numel(rows);
    rr = r(rows,:);
    % Bin by the first knot at/above r. Reverse cumulative moments give
    % exact means at every knot without rounding the measured values.
    bin = min(p.gridN,ceil(rr*p.gridN/p.capacity));
    ind = 1+bin+(0:h-1)*(p.gridN+1);
    sz = [(p.gridN+1)*h,1];
    nr = reshape(accumarray(ind(:),1,sz),p.gridN+1,h);
    sr = reshape(accumarray(ind(:),rr(:),sz),p.gridN+1,h);
    tailN = flipud(cumsum(flipud(nr(2:end,:)),1));
    tailS = flipud(cumsum(flipud(sr(2:end,:)),1));
    f.hinge(1:end-1,:,t) = p.etaD*max(0,tailS-f.x(1:end-1).*tailN)/numel(rows);
end
assert(sum(f.count)==size(r,1));
end
