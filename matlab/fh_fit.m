function pol = fh_fit(f,p,lambda,floorFraction,flat)
%FH_FIT Periodic stochastic dynamic program with a convex outage-loss term.
% Each policy consists of three next-state thresholds per clock slot and home.
% The static baseline is re-optimized on [reserve, capacity], not post-clipped.
if nargin<5, flat=false; end
assert(lambda>=0 && floorFraction>=0 && floorFraction<1);
cut = round(floorFraction*p.gridN);
assert(abs(cut-floorFraction*p.gridN)<1e-7, 'Choose a floor on the state grid.');
x = f.x(cut+1:end);
dx = p.capacity/p.gridN;
K = numel(x);
H = numel(f.home);
Q = p.samples;
assert(size(f.net,3)==Q && K>=2 && p.cycles>=2);
pol.buy = zeros(192,H);
pol.hold = pol.buy;
pol.solar = pol.buy;
pol.floor = floorFraction;
pol.lambda = lambda;
pol.flat = flat;
pol.home = f.home;
pol.residual = zeros(4,p.cycles);
pol.convexError = 0;
pol.iterations = zeros(4,H);
pol.finalChange = zeros(4,H);
for season = 1:4
    slots = (season-1)*48+(1:48);
    V = zeros(K,H);
    active = 1:H;
    if flat
        meanHinge = mean(f.hinge(cut+1:end,:,slots),3);
    end
    for pass = 1:p.cycles
        h = numel(active);
        offset = (0:h-1)*K;
        anchor = V;
        for k = 48:-1:1
            t = slots(k);
            price = p.price(k);
            % The same convex continuation curve gives the three shadow prices.
            slopes = [price/p.etaC+p.wear, price*p.etaD-p.wear, ...
                      p.export/p.etaC+p.wear];
            assert(all(diff(slopes)<=0),'Price order incompatible with threshold rule.');
            % If marginal costs tie, every baseline retains the larger DC
            % state. Otherwise an arbitrary tie can create free resilience.
            dv = diff(V,1,1);
            ib = 1+sum(dv <= -dx*slopes(1)+1e-12,1);
            id = 1+sum(dv <= -dx*slopes(2)+1e-12,1);
            is = 1+sum(dv <= -dx*slopes(3)+1e-12,1);
            buy = reshape(x(ib),1,h);
            hold = reshape(x(id),1,h);
            solar = reshape(x(is),1,h);
            assert(all(buy<=hold & hold<=solar));
            pol.buy(t,active) = buy;
            pol.hold(t,active) = hold;
            pol.solar(t,active) = solar;
            % Integrate over a stratified empirical net-demand distribution.
            % Split by scenario to bound memory on laptops.
            value = zeros(K,h);
            for q = 1:Q
                net = f.net(1,active,q,t);
                [next,g] = fh_step(x,net,buy,hold,solar,p);
                pos = min(K-1,max(0,(next-x(1))/dx));
                left = min(K-2,floor(pos));
                alpha = pos-left;
                j = left+1+offset;
                future = V(j).*(1-alpha)+V(j+1).*alpha;
                stage = max(g,0)*price + min(g,0)*p.export + p.wear*abs(next-x);
                value = value + stage + future;
            end
            V = value/Q;
            if lambda>0
                if flat
                    V = V+lambda*meanHinge(:,active);
                else
                    V = V+lambda*f.hinge(cut+1:end,active,t);
                end
            end
            V = V - V(end,:);
            if K>2
                curv = diff(V,2,1);
                pol.convexError = max(pol.convexError,-min(curv(:)));
            end
        end
        % A few low-throughput homes require many more daily sweeps.
        % Keep every unconverged column active and stop each converged one.
        change = max(abs(V-anchor),[],1);
        pol.finalChange(season,active) = change;
        pol.iterations(season,active) = pass;
        pol.residual(season,pass) = max(pol.finalChange(season,:));
        keep = change >= p.periodTol;
        if ~any(keep)
            pol.residual(season,pass:end) = pol.residual(season,pass);
            break
        end
        V = V(:,keep);
        active = active(keep);
    end
end
assert(pol.convexError<1e-7,'Loss of value convexity. Check dynamics and grid.');
end
