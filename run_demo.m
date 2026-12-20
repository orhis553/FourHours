function report=run_demo()
%RUN_DEMO Run from the project root. Does not need the historical data.
root=fileparts(mfilename('fullpath'));
addpath(fullfile(root,'matlab'),fullfile(root,'simulink'),fullfile(root,'tests'));
out=fullfile(root,'build');
if ~isfolder(out), mkdir(out); end
report.properties=test_fourhours(out);
if exist('OCTAVE_VERSION','builtin') || isempty(ver('simulink'))
    fprintf('Only numerical reference executed. Simulink is required for native verification.\n');
    cases=fh_cases();
    for i=1:numel(cases)
        c=cases(i);
        a=fh_reference(c.u,c.initial,fh_config());
        fprintf('%s: %.6f kWh unmet AC energy.\n',c.name,sum(a(:,5)));
    end
    return
end
report.native=fh_validate(out);
fprintf('Open build/FourHoursEMS.slx and run the built-in two-day example.\n');
end
