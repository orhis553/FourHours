function p = fh_config()
%FH_CONFIG Assumptions for energy at the AC bus and usable DC storage.
% All interval flows are kWh, states are kWh DC, prices are illustrative AUD/kWh.
p.dt = 0.5;                       % hours
p.capacity = 5.0;                 % usable storage
p.power = 2.5;                    % AC kW in either direction
p.etaC = 0.95;
p.etaD = 0.95;
p.critical = 0.40;                % fraction of general consumption
p.steps = 8;                      % interruption length in samples
p.wear = 0.00;                    % optional cost per kWh DC throughput
p.export = 0.06;
p.price = 0.30 * ones(48,1);
p.price(1:12) = 0.16;            % 00:00--06:00, local meter clock
p.price(33:42) = 0.52;           % 16:00--21:00
p.gridN = 50;                     % 51 knots including endpoints
p.samples = 11;                   % equal-mass net-demand scenarios
p.cycles = 96;                    % maximum complete daily sweeps, per home
p.periodTol = 1e-10;              % normalized value change in AUD
p.budget = 0.02;
p.tie = 'retain';
p.tol = 1e-8;
end
