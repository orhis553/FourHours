function [loss, energy, stepLoss, spill] = fh_island(deficit, initial, p)
%FH_ISLAND Independent chronological simulation, one row per time step.
% Columns represent different paths. No grid, perfect self-consumption, no foresight.
n = size(deficit,1);
energy = zeros(n+1,size(deficit,2));
stepLoss = zeros(size(deficit));
spill = zeros(size(deficit));
energy(1,:) = initial;
assert(all(energy(1,:) >= -p.tol & energy(1,:) <= p.capacity+p.tol));
for k = 1:n
    available = energy(k,:);
    supplied = min(min(p.power*p.dt, max(deficit(k,:),0)), p.etaD*available);
    charge = min(min(p.power*p.dt, max(-deficit(k,:),0)), ...
                 (p.capacity-available)/p.etaC);
    energy(k+1,:) = min(p.capacity,max(0,available+p.etaC*charge-supplied/p.etaD));
    stepLoss(k,:) = max(0,deficit(k,:)-supplied);
    spill(k,:) = max(0,-deficit(k,:)-charge);
end
loss = sum(stepLoss,1);
end
