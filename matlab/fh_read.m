function y = fh_read(cache, year, columns)
%FH_READ Extract a subset of homes from analysis/export_meters.py output.
y = load(fullfile(cache, sprintf('year_%d.mat',year)));
if nargin > 2
    y.loadAC = y.loadAC(:,columns);
    y.pvAC = y.pvAC(:,columns);
    y.home = y.home(columns);
    y.isClean = y.isClean(columns);
    y.isActual = y.isActual(:,columns);
end
y.isClean = logical(y.isClean);
y.net = y.loadAC - y.pvAC;
[y.row,y.season,y.slot] = fh_calendar(size(y.net,1));
assert(all(isfinite(y.net(:))) && all(y.loadAC(:)>=0) && all(y.pvAC(:)>=0));
assert(all(all(y.isActual(:,y.isClean))));
end
