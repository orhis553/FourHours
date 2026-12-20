function report = fh_validate(out)
%FH_VALIDATE Compile, reload and compare six closed-loop signals in every case.
if nargin==0, out=fullfile(pwd,'build'); end
if ~isfolder(out), mkdir(out); end
c=fh_cases(); p=fh_config();
file=fh_build(out,c(1));
load_system(file);
m='FourHoursEMS';
cleanup=onCleanup(@() close_system(m,0)); %#ok<NASGU>
blocks=find_system(m,'Type','Block');
report=struct('release',version('-release'),'engine',version, ...
    'blocks',numel(blocks),'cases',numel(c),'sampleSeconds',1800, ...
    'samples',0,'maxAbsKWh',0,'maxPerChannel',zeros(1,6));
fprintf('Compiled and reopened %s, %d blocks.\n',m,numel(blocks));
fid=fopen(fullfile(out,'simulink_cases.csv'),'w'); assert(fid>=0);
finish=onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid,'case,steps,max_abs_kwh,unserved_kwh,ending_dc_kwh\n');
for i=1:numel(c)
    z=c(i);
    ts=(0:size(z.u,1)-1)'*1800;
    cfg=Simulink.SimulationInput(m);
    cfg=cfg.setVariable('fh_signal',[ts z.u],'Workspace',m);
    cfg=cfg.setVariable('fh_initial',z.initial,'Workspace',m);
    cfg=cfg.setModelParameter('StopTime',num2str(ts(end)));
    run=sim(cfg);
    logged=run.get('fh_log');
    times=run.get('tout');
    assert(isequal(times(:),ts),'Wrong timestamps for %s.',z.name);
    assert(isequal(size(logged),[numel(ts),6]),'Unexpected log shape for %s.',z.name);
    trace=logged(:,[6 5 4 1 2 3]);
    ref=fh_reference(z.u,z.initial,p);
    err=max(abs(trace-ref),[],1);
    fprintf('%-18s | %3d steps | max %.3g kWh | loss %.6f kWh\n',z.name,numel(ts),max(err),sum(trace(:,5)));
    fprintf(fid,'%s,%d,%.15g,%.12g,%.12g\n',z.name,numel(ts),max(err),sum(trace(:,5)),trace(end,2));
    assert(all(isfinite(trace(:))) && max(err)<1e-8,'Parity failed for %s.',z.name);
    assert(all(abs(trace(z.u(:,3)==0,4))<1e-9),'Meter not isolated');
    report.samples=report.samples+numel(ts);
    report.maxPerChannel=max(report.maxPerChannel,err);
    report.maxAbsKWh=max(report.maxAbsKWh,max(err));
    if i<=2
        dat=array2table([ts z.u trace],'VariableNames', ...
            {'seconds','load','pv','online','buy','hold','solar','entry','next','charge','grid','loss','spill'});
        writetable(dat,fullfile(out,[z.name '.csv']));
    end
end
report.comparisons=report.samples*6;
j=fopen(fullfile(out,'native.json'),'w'); assert(j>=0);
fprintf(j,'%s\n',jsonencode(report)); fclose(j);
disp(report);
% Export real model canvases for the walkthrough. No GUI capture is required.
if isunix && ~ismac && isempty(getenv('DISPLAY'))
    fprintf('Native simulation passed. Set DISPLAY to export the diagrams.\n');
    return
end
targets={m,[m '/Grid relay'],[m '/Dispatch'],[m '/AC-DC battery'],[m '/Power balance']};
fn={'overview','grid_relay','dispatch','battery','balance'};
for i=1:numel(targets)
    target=targets{i};
    open_system(target);
    set_param(target,'ZoomFactor','FitSystem');
    print(['-s' target],'-dpng','-r180',fullfile(out,[fn{i} '.png']));
end
end
