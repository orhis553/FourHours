function [after, grid, charge, served] = fh_step(before, net, buy, hold, solar, p)
%FH_STEP Project a price-aware storage policy onto the feasible AC/DC flows.
% Net AC demand is positive. A positive grid value means import.
% buy <= hold <= solar are the DC thresholds for the next interval boundary.
% No look-ahead data or optimization package is needed at the device.
cap = p.dt * p.power;
pvRoom = min(max(-net,0),cap) * p.etaC;
up = min(cap*p.etaC, max(max(0,buy-before), min(pvRoom,max(0,solar-before))));
down = min(min(max(0,net),cap)/p.etaD, max(0,before-hold));
after = min(p.capacity, max(0,before+up-down));
charge = max(0,after-before) / p.etaC;
served = max(0,before-after) * p.etaD;
grid = net + charge - served;
end
