function bill = fh_energy_bill(y,p)
%FH_ENERGY_BILL PV-only reference with no storage or service charges.
bill = sum(max(0,y.net).*p.price(y.slot)+min(0,y.net)*p.export,1);
end
