function result = fh_score(y,pol,p)
%FH_SCORE Evaluate surprise outages at the START of every complete window.
a = fh_replay(y,pol,p,true);
[r,b] = fh_hinge(p.critical*y.loadAC-y.pvAC,p);
x = a.energy(1:size(r,1),:);
loss = b + p.etaD*max(r-x,0);
result = [y.home; double(y.isClean); a.bill; 1000*mean(loss,1); ...
          100*mean(loss<=p.tol,1); mean(x,1); a.import; a.export; ...
          a.efc; a.peak; a.refill; 1000*mean(b,1)]';
assert(a.maxResidual<1e-8);
end
