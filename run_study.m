function run_study(cache)
%RUN_STUDY Run the full chronological fit, calibration and MATLAB audit.
% Run prepare.py and export_meters.py first. The default cache is local.
root=fileparts(mfilename('fullpath'));
if nargin==0, cache=fullfile(root,'cache'); end
addpath(fullfile(root,'matlab'));
assert(isfile(fullfile(cache,'year_2010.mat')),'Prepare the three meter years first.');
fh_bank(cache);
fh_calibrate(cache);
fh_audit(cache,fullfile(cache,'matlab_audit'));
fh_feeder(cache);
fh_numerics(cache);
fh_horizon_check(cache);
end
