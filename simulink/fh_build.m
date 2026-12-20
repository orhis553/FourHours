function file = fh_build(out,c)
%FH_BUILD Build the FourHours discrete AC/DC model from native Simulink blocks.
% Each tick is 1800 s. All data paths carry interval kWh or usable DC kWh.
% No callbacks, third-party blocksets, MATLAB Function blocks or S-functions.
if nargin<1, out=fullfile(pwd,'build'); end
if nargin<2, a=fh_cases(); c=a(1); end
if ~isfolder(out), mkdir(out); end
community=isfield(c,'homes') && c.homes>1;
if community, m='FourHoursFeeder'; else, m='FourHoursEMS'; end
if bdIsLoaded(m)
    error('Close the open %s model before regenerating it.',m);
end
load_system('simulink');
new_system(m);
keep=onCleanup(@() close_system(m,0));
p=fh_config();
assign_data(m,c,p);
set_param(m,'SolverType','Fixed-step','Solver','FixedStepDiscrete', ...
    'FixedStep','1800','StartTime','0','StopTime','fh_stop', ...
    'ReturnWorkspaceOutputs','on','SaveTime','on','TimeSaveName','tout', ...
    'SaveOutput','off','SignalLogging','off','BlockReduction','off');
add(m,'Sources/From Workspace','Meter and bids',[35 185 175 235], ...
    'VariableName','fh_signal','SampleTime','1800','Interpolate','off', ...
    'OutputAfterFinalValue','Holding final value');
sub(m,'Grid relay',[245 148 405 272],[0.83 0.925 1]);
sub(m,'Dispatch',[485 140 655 285],[0.77 0.94 0.89]);
sub(m,'AC-DC battery',[735 152 900 273],[1 0.914 0.735]);
sub(m,'Power balance',[990 137 1150 288],[0.85 0.9 0.98]);
if community
    sub(m,'Shared limit',[715 142 890 277],[0.96 0.855 0.92]);
    fh_limit_blocks([m '/Shared limit']);
end
relay([m '/Grid relay']);
dispatch([m '/Dispatch']);
battery([m '/AC-DC battery']);
ledger([m '/Power balance']);
if community
    n=c.homes;
    set_param([m '/Grid relay/Six channels'],'Outputs',mat2str([n n 1 n n n]));
    set_param([m '/Grid relay/Zero'],'Value',sprintf('zeros(1,%d)',n));
    set_param([m '/Grid relay/Full'],'Value',sprintf('eh_cap*ones(1,%d)',n));
    set_param([m '/Power balance/Zero'],'Value',sprintf('zeros(1,%d)',n));
end
add(m,'Discrete/Unit Delay','Stored energy',[715 380 795 427], ...
    'SampleTime','1800','InitialCondition','fh_initial','Orientation','left');
add(m,'Signal Routing/Mux','Trace',[1230 126 1236 315],'Inputs','6','ShowName','off');
add(m,'Sinks/To Workspace','Audit log',[1310 189 1445 241], ...
    'VariableName','fh_log','SaveFormat','Array','MaxDataPoints','inf');
add(m,'Sinks/Scope','Scope',[1325 307 1375 349]);
wire(m,'Meter and bids/1','Grid relay/1');
wire(m,'Grid relay/1','Dispatch/1');
wire(m,'Grid relay/2','Dispatch/2');
if community
    wire(m,'Dispatch/1','Shared limit/1');
    wire(m,'Grid relay/1','Shared limit/2');
    wire(m,'Shared limit/1','AC-DC battery/1');
else
    wire(m,'Dispatch/1','AC-DC battery/1');
end
wire(m,'AC-DC battery/1','Power balance/2');
wire(m,'AC-DC battery/2','Stored energy/1');
wire(m,'Stored energy/1','Dispatch/3');
wire(m,'Stored energy/1','AC-DC battery/2');
wire(m,'Grid relay/1','Power balance/1');
wire(m,'Grid relay/3','Power balance/3');
wire(m,'Power balance/1','Trace/1');
wire(m,'Power balance/2','Trace/2');
wire(m,'Power balance/3','Trace/3');
wire(m,'AC-DC battery/1','Trace/4');
wire(m,'AC-DC battery/2','Trace/5');
wire(m,'Stored energy/1','Trace/6');
wire(m,'Trace/1','Audit log/1');
wire(m,'Trace/1','Scope/1');
if community
    label(m,'FOURHOURS     /     Eight solar homes sharing one import limit',[35 16],17);
    label(m,'A common multiplier adjusts only grid-funded charging.',[900 55],11);
else
    label(m,'FOURHOURS     /     Home battery dispatch and island operation',[35 16],17);
end
label(m,'30 min per sample     |     AC flows in kWh     |     DC state in usable kWh',[35 55],11);
label(m,'Grid down: serve critical demand, isolate the meter and curtail excess PV.',[35 474],11);
label(m,'Log order: import, shortfall, spill, charge, next state, entry state.',[835 474],11);
set_param(m,'SimulationCommand','update');
check_ports(m);
file=fullfile(out,[m '.slx']);
save_system(m,file);
clear keep
end

function assign_data(m,c,p)
w=get_param(m,'ModelWorkspace');
t=(0:size(c.u,1)-1)'*1800;
assignin(w,'fh_signal',[t c.u]);
assignin(w,'fh_initial',c.initial);
assignin(w,'fh_stop',t(end));
assignin(w,'eh_cap',p.capacity);
assignin(w,'eh_limit',p.power*p.dt);
assignin(w,'eh_ec',p.etaC);
assignin(w,'eh_ed',p.etaD);
assignin(w,'eh_critical',p.critical);
if isfield(c,'ceiling'), assignin(w,'fh_allowance',c.ceiling*p.dt); end
end

function relay(s)
in(s,'Inputs',1,30,190);
add(s,'Signal Routing/Demux','Six channels',[105 58 111 352],'Outputs','6','ShowName','off');
wire(s,'Inputs/1','Six channels/1');
gain(s,'Critical share','eh_critical',215,125);
sw(s,'Select load',365,85);
math(s,'Net AC','+-',515,85);
% Separate bids are assembled explicitly below. No economic target survives a trip.
add(s,'Signal Routing/Mux','Bids',[670 229 676 382],'Inputs','3','ShowName','off');
constant(s,'Zero','0',240,413);
constant(s,'Full','eh_cap',400,475);
for k=1:3
    id=sprintf('Bid %d',k);
    sw(s,id,510,166+70*k);
    wire(s,sprintf('Six channels/%d',k+3),[id '/1']);
    wire(s,'Six channels/3',[id '/2']);
    if k==3, src='Full/1'; else, src='Zero/1'; end
    wire(s,src,[id '/3']);
    wire(s,[id '/1'],sprintf('Bids/%d',k));
end
out(s,'Net',1,805,85); out(s,'Targets',2,805,305); out(s,'Online',3,805,445);
wire(s,'Six channels/1','Critical share/1'); wire(s,'Six channels/1','Select load/1');
wire(s,'Six channels/3','Select load/2'); wire(s,'Critical share/1','Select load/3');
wire(s,'Select load/1','Net AC/1'); wire(s,'Six channels/2','Net AC/2');
wire(s,'Net AC/1','Net/1'); wire(s,'Bids/1','Targets/1');
wire(s,'Six channels/3','Online/1');
end

function dispatch(s)
in(s,'Net',1,28,58); in(s,'Targets',2,28,205); in(s,'Energy',3,28,410);
add(s,'Signal Routing/Demux','Thresholds',[112 128 118 315],'Outputs','3','ShowName','off');
wire(s,'Targets/1','Thresholds/1');
math(s,'Buy gap','+-',202,124); gain(s,'Grid ask','1/eh_ec',330,124);
math(s,'PV gap','+-',202,300); gain(s,'PV ask','1/eh_ec',330,300);
math(s,'Available','+-',202,212); gain(s,'Deliverable','eh_ed',330,212);
gain(s,'Surplus','-1',355,52);
mm(s,'Capture','min',475,300); mm(s,'Charge ask','max',620,125);
mm(s,'Cover load','min',480,213);
sat(s,'Charge','0','inf',755,125); sat(s,'Discharge','0','inf',755,213);
math(s,'Signed request','+-',890,165); out(s,'Request',1,1020,165);
wire(s,'Thresholds/1','Buy gap/1'); wire(s,'Energy/1','Buy gap/2');
wire(s,'Thresholds/3','PV gap/1'); wire(s,'Energy/1','PV gap/2');
wire(s,'Energy/1','Available/1'); wire(s,'Thresholds/2','Available/2');
wire(s,'Buy gap/1','Grid ask/1'); wire(s,'PV gap/1','PV ask/1');
wire(s,'Available/1','Deliverable/1'); wire(s,'Net/1','Surplus/1');
wire(s,'Surplus/1','Capture/1'); wire(s,'PV ask/1','Capture/2');
wire(s,'Net/1','Cover load/1'); wire(s,'Deliverable/1','Cover load/2');
wire(s,'Grid ask/1','Charge ask/1'); wire(s,'Capture/1','Charge ask/2');
wire(s,'Charge ask/1','Charge/1'); wire(s,'Cover load/1','Discharge/1');
wire(s,'Charge/1','Signed request/1'); wire(s,'Discharge/1','Signed request/2');
wire(s,'Signed request/1','Request/1');
end

function battery(s)
in(s,'Request',1,30,92); in(s,'Energy',2,30,335);
sat(s,'Inverter limit','-eh_limit','eh_limit',160,92);
constant(s,'Capacity','eh_cap',130,242);
math(s,'Free space','+-',257,242); gain(s,'Max AC in','1/eh_ec',380,242);
gain(s,'Max AC out','-eh_ed',375,335);
mm(s,'Upper','min',490,111); mm(s,'Lower','max',610,128);
sat(s,'Positive','0','inf',715,209); sat(s,'Negative','-inf','0',715,290);
gain(s,'Stored','eh_ec',830,209); gain(s,'Withdrawal','1/eh_ed',830,290);
math(s,'Update','+++',947,271); sat(s,'Usable range','0','eh_cap',1050,271);
out(s,'Flow',1,1175,128); out(s,'Next',2,1175,271);
wire(s,'Request/1','Inverter limit/1'); wire(s,'Inverter limit/1','Upper/1');
wire(s,'Capacity/1','Free space/1'); wire(s,'Energy/1','Free space/2');
wire(s,'Free space/1','Max AC in/1'); wire(s,'Max AC in/1','Upper/2');
wire(s,'Energy/1','Max AC out/1'); wire(s,'Upper/1','Lower/1');
wire(s,'Max AC out/1','Lower/2'); wire(s,'Lower/1','Flow/1');
wire(s,'Lower/1','Positive/1'); wire(s,'Lower/1','Negative/1');
wire(s,'Positive/1','Stored/1'); wire(s,'Negative/1','Withdrawal/1');
wire(s,'Stored/1','Update/1'); wire(s,'Withdrawal/1','Update/2');
wire(s,'Energy/1','Update/3'); wire(s,'Update/1','Usable range/1');
wire(s,'Usable range/1','Next/1');
end

function ledger(s)
in(s,'Net',1,25,70); in(s,'Flow',2,25,165); in(s,'Online',3,25,285);
math(s,'AC residual','++',155,110); constant(s,'Zero','0',225,225);
sw(s,'Meter',350,86); sw(s,'Island',350,231);
sat(s,'Unserved','0','inf',535,218); gain(s,'Negate','-1',505,321);
sat(s,'Curtailed','0','inf',630,321);
out(s,'Grid',1,767,86); out(s,'Loss',2,767,218); out(s,'Spill',3,767,321);
wire(s,'Net/1','AC residual/1'); wire(s,'Flow/1','AC residual/2');
wire(s,'AC residual/1','Meter/1'); wire(s,'Online/1','Meter/2'); wire(s,'Zero/1','Meter/3');
wire(s,'Zero/1','Island/1'); wire(s,'Online/1','Island/2'); wire(s,'AC residual/1','Island/3');
wire(s,'Meter/1','Grid/1'); wire(s,'Island/1','Unserved/1'); wire(s,'Unserved/1','Loss/1');
wire(s,'Island/1','Negate/1'); wire(s,'Negate/1','Curtailed/1'); wire(s,'Curtailed/1','Spill/1');
end

function sub(s,n,pos,color)
add(s,'Ports & Subsystems/Subsystem',n,pos,'BackgroundColor',mat2str(color),'FontSize','11');
Simulink.SubSystem.deleteContents([s '/' n]);
end
function add(s,path,n,pos,varargin)
if strcmp(s,'FourHoursFeeder') && pos(1)>=700 && ~strcmp(n,'Shared limit')
    pos=pos+[265 0 265 0];
end
add_block(['simulink/' path],[s '/' n],'Position',pos,varargin{:});
end
function in(s,n,k,x,y)
add(s,'Ports & Subsystems/In1',n,[x y-7 x+30 y+7],'Port',num2str(k));
end
function out(s,n,k,x,y)
add(s,'Ports & Subsystems/Out1',n,[x y-7 x+30 y+7],'Port',num2str(k));
end
function gain(s,n,v,x,y)
add(s,'Math Operations/Gain',n,[x y-18 x+71 y+18],'Gain',v);
end
function constant(s,n,v,x,y)
add(s,'Sources/Constant',n,[x y-15 x+62 y+15],'Value',v);
end
function math(s,n,signs,x,y)
add(s,'Math Operations/Sum',n,[x y-22 x+38 y+22],'Inputs',signs,'IconShape','rectangular');
end
function mm(s,n,op,x,y)
add(s,'Math Operations/MinMax',n,[x y-19 x+60 y+19],'Function',op,'Inputs','2');
end
function sat(s,n,lo,hi,x,y)
add(s,'Discontinuities/Saturation',n,[x y-17 x+62 y+17],'LowerLimit',lo,'UpperLimit',hi);
end
function sw(s,n,x,y)
add(s,'Signal Routing/Switch',n,[x y-24 x+52 y+24],'Criteria','u2 >= Threshold','Threshold','0.5');
end
function wire(s,src,dst)
add_line(s,src,dst,'autorouting','smart');
end
function label(s,str,xy,sz)
a=Simulink.Annotation(s,str); a.Position=xy; a.FontSize=sz;
end
function check_ports(m)
blocks=find_system(m,'Type','Block');
for i=1:numel(blocks)
    ph=get_param(blocks{i},'PortHandles');
    pins=[ph.Inport(:);ph.Outport(:)];
    for j=1:numel(pins)
        assert(get_param(pins(j),'Line')~=-1,'Open signal port in %s',blocks{i});
    end
end
end
