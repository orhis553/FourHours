function fh_audit(cache, out)
%FH_AUDIT Recompute the main test metrics in MATLAB for independent comparison.
if ~isfolder(out), mkdir(out); end
p = fh_config();
y = fh_read(cache,2012);
keys = {'economic','fixed_02','fixed_05','fixed_020','flat_020','clock_020'};
for j = 1:numel(keys)
    key=keys{j};
    f = load(fullfile(cache,[key '.mat']),'pol');
    assert(isequal(f.pol.p,p));
    result = fh_score(y,f.pol,p);
    dlmwrite(fullfile(out,[key '.csv']),result,'precision','%.13g','delimiter',',');
    avg = mean(result(y.isClean,3:5),1);
    fprintf('%s (MATLAB source): bill %.4f AUD, loss %.5f Wh, intact %.4f %%\n',key,avg);
end
end
