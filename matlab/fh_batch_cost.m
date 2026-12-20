function bill = fh_batch_cost(y,p,pol)
%FH_BATCH_COST Replay several policies together on calibration inputs only.
assert(y.year==2011, 'Monetary calibration must use the second year.');
H = numel(y.home);
n = size(pol.buy,2)/H;
assert(n==round(n));
idx = repmat(1:H,1,n);
E = p.capacity * ones(1,H*n);
bill = zeros(size(E));
for k = 1:size(y.net,1)
    t = y.row(k);
    [E,g] = fh_step(E,y.net(k,idx),pol.buy(t,:),pol.hold(t,:),pol.solar(t,:),p);
    bill = bill + max(0,g)*p.price(y.slot(k)) + min(0,g)*p.export;
end
bill = reshape(bill+(p.capacity-E)*min(p.price)/p.etaC,H,n)';
end
