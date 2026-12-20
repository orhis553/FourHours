function [flow, alpha, over] = fh_share(net, request, limitKW, dt)
%FH_SHARE One scalar curtails grid-funded charging across a virtual feeder.
% net and request are signed AC kWh. PV charging and household service have
% priority. over is infeasible residual kW, even with zero grid charging.
buy = max(0,request-max(0,-net));
pre = sum(net+request-buy);
room = max(0,limitKW*dt-pre);
if sum(buy)>0
    alpha = min(1,room/sum(buy));
else
    alpha = 1;
end
flow = request-(1-alpha)*buy;
over = max(0,pre/dt-limitKW);
end
