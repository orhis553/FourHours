function a = fh_replay(y,pol,p,record)
%FH_REPLAY Continuous energy, measured input, seasonal controller, no daily resets.
% Initial storage is full. The annual bill includes an off-peak refill to full.
if nargin<4, record=false; end
[T,H] = size(y.net);
assert(isequal(y.home,pol.home) && size(pol.buy,1)==192);
assert(all(pol.buy(:)>=-p.tol) && all(pol.buy(:)<=pol.hold(:)+p.tol));
assert(all(pol.hold(:)<=pol.solar(:)+p.tol) && all(pol.solar(:)<=p.capacity+p.tol));
E = p.capacity * ones(1,H);
a.bill = zeros(1,H);
a.throughput = zeros(1,H);
a.import = zeros(1,H);
a.export = zeros(1,H);
a.peak = zeros(1,H);
a.power = zeros(T,1);
a.maxResidual = 0;
if record
    a.energy = zeros(T+1,H);
    a.energy(1,:) = E;
    a.grid = zeros(T,H);
end
for k = 1:T
    t = y.row(k);
    [Z,G,C,D] = fh_step(E,y.net(k,:),pol.buy(t,:),pol.hold(t,:),pol.solar(t,:),p);
    a.bill = a.bill + max(G,0)*p.price(y.slot(k)) + min(0,G)*p.export;
    a.throughput = a.throughput + abs(Z-E);
    a.import = a.import + max(G,0);
    a.export = a.export + max(-G,0);
    a.peak = max(a.peak,G/p.dt);
    a.power(k) = sum(G)/p.dt;
    if record
        a.maxResidual = max(a.maxResidual, max(abs(E+C*p.etaC-D/p.etaD-Z)));
        a.energy(k+1,:) = Z;
        a.grid(k,:) = G;
    end
    E = Z;
end
a.terminal = E;
a.refill = (p.capacity-E)/p.etaC;
a.bill = a.bill + a.refill*min(p.price);
a.efc = (a.throughput+p.capacity-E)/(2*p.capacity);
end
