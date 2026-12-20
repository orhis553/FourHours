function fh_bank(cache)
%FH_BANK Fit all policies once using year one. Restart from complete files.
p = fh_config();
profilePath = fullfile(cache,'profiles.mat');
if ~isfile(profilePath)
    clockFit = tic;
    y = fh_read(cache,2010);
    f = fh_profiles(y,p);
    clear y
    fh_save(profilePath,'f',f);
    fprintf('profiles: %.2f s, %d homes, %d starts per home\n', ...
            toc(clockFit),numel(f.home),sum(f.count));
else
    load(profilePath,'f');
end
assert(numel(f.x)==p.gridN+1 && size(f.net,3)==p.samples);
plan = fh_candidates();
for i=1:numel(plan)
    z = plan(i);
    path = fullfile(cache,[z.key '.mat']);
    if isfile(path)
        prior = load(path,'pol');
        if isequal(prior.pol.p,p) && isequal(prior.pol.home,f.home) && ...
           prior.pol.lambda == z.lambda && prior.pol.floor == z.floor && prior.pol.flat == z.flat
            continue
        end
    end
    tick = tic;
    pol = fh_fit(f,p,z.lambda,z.floor,z.flat);
    assert(all(pol.finalChange(:)<p.periodTol), ...
        'Period tolerance missed for %s. Inspect the affected households.',z.key);
    pol.key = z.key;
    pol.p = p;
    fh_save(path,'pol',pol);
    fprintf('%s: %.2f s, max period change %.5g, convex error %.5g\n', ...
             z.key,toc(tick),max(pol.residual(:,end)),pol.convexError);
end
end
