function [reserve, unavoidable] = fh_hinge(netCritical, p)
%FH_HINGE Collapse all overlapping outages into threshold and loss at full charge.
% Input rows are times, columns are distinct homes, with AC deficit positive.
% For entry energy x, exact loss is b + etaD * max(0, r - x).
% This routine is used offline for training labels and evaluation only.
n = size(netCritical,1) - p.steps + 1;
assert(n > 0 && p.steps >= 1 && p.steps == floor(p.steps));
reserve = zeros(n, size(netCritical,2));
unavoidable = zeros(size(reserve));
limit = p.dt * p.power;
for k = p.steps:-1:1
    d = netCritical(k:k+n-1,:);
    raw = reserve + min(max(d,0),limit) / p.etaD ...
                  - min(max(-d,0),limit) * p.etaC;
    unavoidable = unavoidable + max(d-limit,0) + p.etaD*max(raw-p.capacity,0);
    reserve = min(p.capacity,max(0,raw));
end
end
