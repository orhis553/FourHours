function report=fh_validate_community(out,u)
%FH_VALIDATE_COMMUNITY Verify the shared feeder with loose, binding and infeasible caps.
c=fh_community(u);
file=fh_build(out,c);
load_system(file);
m='FourHoursFeeder';
closeOnExit=onCleanup(@() close_system(m,0)); %#ok<NASGU>
p=fh_config();
limits=[30 11 3];
report=struct('blocks',numel(find_system(m,'Type','Block')),'homes',c.homes, ...
    'cases',numel(limits),'comparisons',0,'maxAbsKWh',0);
allRows=[];
for i=1:numel(limits)
    c.ceiling=limits(i);
    [ref,audit]=fh_community_reference(c,p);
    cfg=Simulink.SimulationInput(m);
    cfg=cfg.setVariable('fh_allowance',c.ceiling*p.dt,'Workspace',m);
    simOut=sim(cfg);
    a=simOut.get('fh_log');
    assert(isequal(size(a),size(ref)) && all(isfinite(a(:))));
    err=max(abs(a(:)-ref(:)));
    assert(err<1e-8,'Feeder parity error %.5g kWh',err);
    reported=sum(a(:,1:c.homes),2)/p.dt;
    assert(all(abs(reported-audit(:,1))<1e-8));
    report.comparisons=report.comparisons+numel(ref);
    report.maxAbsKWh=max(report.maxAbsKWh,err);
    limited=sum(audit(:,2)<1-1e-9); unavoidable=sum(audit(:,3)>1e-8);
    fprintf('Shared cap %.1f kW | peak %.2f | limited %d | overloads %d | max gap %.4g\n', ...
        c.ceiling,max(reported),limited,unavoidable,err);
    if i==2, assert(limited>0); end
    if i==3, assert(unavoidable>0); end
    allRows=[allRows; [repmat(c.ceiling,size(a,1),1) (0:size(a,1)-1)'*1800 ...
        reported audit(:,2:3) sum(a(:,c.homes+(1:c.homes)),2)]]; %#ok<AGROW>
end
writetable(array2table(allRows,'VariableNames',{'ceiling_kw','seconds','power_kw', ...
    'share','infeasible_kw','total_loss_kwh'}),fullfile(out,'community.csv'));
fid=fopen(fullfile(out,'community.json'),'w'); assert(fid>=0);
fprintf(fid,'%s\n',jsonencode(report)); fclose(fid);
if ~isunix || ismac || ~isempty(getenv('DISPLAY'))
    open_system(m); print(['-s' m],'-dpng','-r180',fullfile(out,'feeder.png'));
    s=[m '/Shared limit']; open_system(s);
    print(['-s' s],'-dpng','-r180',fullfile(out,'sharing.png'));
end
end
