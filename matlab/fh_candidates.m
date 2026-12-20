function plan = fh_candidates()
%FH_CANDIDATES Common monetary calibration, not hand-picked test thresholds.
weights = [0.002 0.005 0.0125 0.025 0.05 0.1 0.2 0.5 1.5];
plan = struct('key','economic','lambda',0,'floor',0,'flat',false);
for i=1:numel(weights)
    plan(end+1) = struct('key',sprintf('fixed_%02d',i),'lambda',0, ...
                         'floor',i/10,'flat',false); %#ok<AGROW>
    plan(end+1) = struct('key',sprintf('clock_%02d',i),'lambda',weights(i), ...
                         'floor',0,'flat',false); %#ok<AGROW>
    plan(end+1) = struct('key',sprintf('flat_%02d',i),'lambda',weights(i), ...
                         'floor',0,'flat',true); %#ok<AGROW>
end
end
