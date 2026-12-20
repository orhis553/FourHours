function fh_limit_blocks(s)
%FH_LIMIT_BLOCKS Enforce one feeder budget on vector-valued household flows.
% q = grid component of requests, base = load + requested flow - q.
% alpha = clip((allowance-sum(base))/sum(q),0,1). Keep on-site solar.
put('Ports & Subsystems/In1','Requests',[26 65 56 79],'Port','1');
put('Ports & Subsystems/In1','Net loads',[26 302 56 316],'Port','2');
put('Discontinuities/Saturation','Inverter',[105 53 173 91], ...
    'LowerLimit','-eh_limit','UpperLimit','eh_limit');
put('Math Operations/Gain','Reverse',[100 217 145 251],'Gain','-1');
clip('Local PV',205,234,'inf');
sumblk('Subtract PV',305,164,'+-');
clip('Grid request',400,164,'inf');
sumblk('Base flows',550,352,'++-');
sumblk('Total base',660,352,'+');
sumblk('Requested',550,165,'+');
clip('Denominator',675,165,'inf');
set_param([s '/Denominator'],'LowerLimit','1e-12');
put('Sources/Constant','Allowance',[636 246 726 276],'Value','fh_allowance');
sumblk('Headroom',805,272,'+-');
put('Math Operations/Product','Ratio',[911 195 952 252],'Inputs','*/');
clip('Share',1025,225,'1');
put('Math Operations/Product','Admitted',[1160 133 1202 181],'Inputs','**');
sumblk('Recombine',1300,85,'+-+');
put('Ports & Subsystems/Out1','Accepted',[1410 78 1440 92],'Port','1');
line('Requests/1','Inverter/1'); line('Net loads/1','Reverse/1');
line('Reverse/1','Local PV/1'); line('Inverter/1','Subtract PV/1');
line('Local PV/1','Subtract PV/2'); line('Subtract PV/1','Grid request/1');
line('Net loads/1','Base flows/1'); line('Inverter/1','Base flows/2');
line('Grid request/1','Base flows/3'); line('Base flows/1','Total base/1');
line('Grid request/1','Requested/1'); line('Requested/1','Denominator/1');
line('Allowance/1','Headroom/1'); line('Total base/1','Headroom/2');
line('Headroom/1','Ratio/1'); line('Denominator/1','Ratio/2'); line('Ratio/1','Share/1');
line('Grid request/1','Admitted/1'); line('Share/1','Admitted/2');
line('Inverter/1','Recombine/1'); line('Grid request/1','Recombine/2');
line('Admitted/1','Recombine/3'); line('Recombine/1','Accepted/1');

    function put(lib,name,pos,varargin)
        add_block(['simulink/' lib],[s '/' name],'Position',pos,varargin{:});
    end
    function line(src,dst)
        add_line(s,src,dst,'autorouting','smart');
    end
    function clip(name,x,y,upper)
        put('Discontinuities/Saturation',name,[x y-16 x+60 y+16], ...
            'LowerLimit','0','UpperLimit',upper);
    end
    function sumblk(name,x,y,signs)
        put('Math Operations/Sum',name,[x y-22 x+40 y+22], ...
            'IconShape','rectangular','Inputs',signs);
    end
end
