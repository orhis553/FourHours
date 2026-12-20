"use strict";
const $=id=>document.getElementById(id);
const data=JSON.parse($('data').textContent);
const clock=i=>String(Math.floor(i/2)%24).padStart(2,'0')+':'+(i%2?'30':'00');
const signed=x=>(x>=0?'+':'−')+Math.abs(x).toFixed(2);
const sea='#007869', orange='#c05231', blue='#496bbb', gray='#526b75';
const fmt=(x,n=2)=>Number(x).toLocaleString('en-AU',{minimumFractionDigits:n,maximumFractionDigits:n});
let mode='home', state={}, exportRows=[], busy=false;

function setMode(m) {
  mode=m; state={start:39,span:8,frac:40,solar:100,limit:11,budget:2};
  document.querySelectorAll('nav button').forEach(el=>el.setAttribute('aria-pressed',el.dataset.view===mode));
  const copy={
    home:['01  /  Synthetic Simulink fixture','When the lights go out',
      'Compare a price-only battery with FourHours on the same two-day trace. Move the outage through day one.'],
    feeder:['02  /  Native Simulink output','Eight homes, one shared limit',
      'Compare the recorded import traces under three limits. Ordinary household loads take priority over grid charging.'],
    study:['03  /  Ausgrid meter replay','What does backup cost?',
      'Explore five calibration allowances. Each point is a separate simulation of the same 264 homes from July 2012 through June 2013.']
  }[mode];
  ['kicker','title','lead'].forEach((id,i)=>$(id).textContent=copy[i]);
  if (mode==='home') {
    const slider=(k,title,min,max,step,lo,hi)=>
      '<div><label for="'+k+'">'+title+'</label><output id="v'+k+'" for="'+k+'"></output></div>'+
      '<input id="'+k+'" type="range" min="'+min+'" max="'+max+'" step="'+step+'" value="'+state[k]+'">'+
      '<small><span>'+lo+'</span><span>'+hi+'</span></small>';
    $('tools').innerHTML='<h2>Outage settings</h2>'+
      slider('start','Grid failure',0,47,1,'00:00','23:30')+
      slider('span','Duration',2,24,1,'1 h','12 h')+
      slider('frac','Critical load',10,100,5,'10%','100%')+
      slider('solar','Solar output',0,150,5,'0%','150%')+
      '<hr><p>5 kWh usable · 2.5 kW inverter<br>95% efficiency in each direction</p>';
    $('tools').querySelectorAll('input').forEach(el=>el.oninput=()=>{state[el.id]=+el.value;paint()});
    $('method').innerHTML='<p>The default inputs and targets come from two native Simulink traces. The browser checks all six signals before displaying the results. Stored energy starts at 2.2 kWh. Changing an input reruns the battery equations here with the same thresholds, without retraining.</p><p>Positive flow charges the battery. When isolated, the inverter prioritizes critical demand, exports no energy to the grid and spills unused PV. The graph shows DC energy at half-hour boundaries. The CSV covers both days and uses interval kWh. Step zero starts at midnight.</p>';
  } else if (mode==='feeder') {
    const choices=[[30,'30 kW · loose','Requests can pass unchanged.'],
      [11,'11 kW · binding','Share the charging headroom.'],[3,'3 kW · infeasible','Expose the residual overload.']];
    $('tools').innerHTML='<h2>Import limit</h2>'+choices.map(r=>
      '<button class="option" data-value="'+r[0]+'">'+r[1]+'<small>'+r[2]+'</small></button>').join('')+
      '<hr><p>Three recorded 48-hour runs. The homes share a grid connection and disconnect together at 19:30 on day one.</p>';
    $('tools').querySelectorAll('button').forEach(el=>el.onclick=()=>{state.limit=+el.dataset.value;paint()});
    $('method').innerHTML='<p>Each home requests an AC flow. The coordinator subtracts charging supplied by the grid, sums remaining net demand and divides the available headroom among requests in proportion to their size. It never sheds ordinary load to enforce the ceiling. Residual overloads identify infeasible intervals.</p><p>This synthetic eight-home run is separate from the 264-home virtual feeder. The trace comes from a native Simulink log. Positive values are net imports and negative values are net exports.</p>';
  } else {
    $('tools').innerHTML='<h2>Budget allowance</h2><div class="seg">'+[.5,1,2,4,8].map(q=>
      '<button data-value="'+q+'">'+q+'%</button>').join('')+
      '</div><hr><p>Extra spending above price-only dispatch allowed during calibration, measured as a percentage of the PV-only variable bill. Realized bills can differ the following year.</p>'+
      '<div><h3>Same comparison</h3></div><p>Four-hour interruptions · 40% critical load · all complete start times · 264 households.</p>'+
      '<div><h3>What was measured?</h3></div><p>Household demand and solar generation. Prices, battery operation and interruptions are modeled.</p>';
    $('tools').querySelectorAll('button').forEach(el=>el.onclick=()=>{state.budget=+el.dataset.value;paint()});
    $('method').innerHTML='<p>The first meter year fits net-demand distributions and shortfall curves. The second sets a common household-specific allowance. The third measures performance. The connecting segments show the order of the five tested settings.</p><p>The 4,623,432 windows overlap. The main 95% interval uses 10,000 paired resamples of households. The clock-blind comparison averages the outage curve across each quarter while keeping time-varying tariffs and net-demand profiles.</p>';
  }
  paint();
}
function badge(s,bad=false) {
  $('badge').className=bad?'warn':'';
  $('badge').innerHTML='<i></i>'+s;
}
function legend(a) {
  $('legend').innerHTML=a.map(([label,k])=>'<span class="'+k+'"><i></i>'+label+'</span>').join('');
}
function cards(a) {
  $('metrics').innerHTML=a.map(([k,v,desc])=>
    '<article class="box metric"><h3>'+k+'</h3><strong>'+v+'</strong><p>'+desc+'</p></article>').join('');
}
function chart(o) {
  const el=$('chart'),w=Math.max(238,Math.round(el.getBoundingClientRect().width)),h=w<500?247:300;
  const pad=w<450?32:44,end=w-13,top=38,bot=h-36;
  const X=x=>pad+(end-pad)*(x-o.xmin)/(o.xmax-o.xmin);
  const Y=y=>bot-(bot-top)*(y-o.min)/(o.max-o.min);
  el.setAttribute('viewBox','0 0 '+w+' '+h);
  el.setAttribute('aria-label',o.alt);
  let q='';
  const text=(x,y,t,c=gray,anchor='middle',size=11,bold=450)=>
    '<text x="'+x+'" y="'+y+'" font-size="'+size+'" font-weight="'+bold+'" fill="'+c+'" text-anchor="'+anchor+'">'+t+'</text>';
  const line=(x1,y1,x2,y2,c,sw=1,dash='')=>
    '<path d="M'+x1+','+y1+' L'+x2+','+y2+'" stroke="'+c+'" stroke-width="'+sw+'" fill="none" stroke-dasharray="'+dash+'"/>';
  if (o.shade) {
    let [a,b]=o.shade;
    q+='<rect x="'+X(a)+'" y="'+top+'" width="'+(X(b)-X(a))+'" height="'+(bot-top)+'" fill="#fcf0dc"/>';
    q+=line(X(a),top,X(a),bot,'#d89a4f',1,'4 4')+line(X(b),top,X(b),bot,'#d89a4f',1,'4 4');
    if(w>490)q+=text(Math.max(52,(X(a)+X(b))/2),22,'GRID OFF','#966327','middle',10,700);
  }
  for(let k of o.yticks) {
    q+=line(pad,Y(k),end,Y(k),k===0?'#abbec1':'#dfe8e8');
    q+=text(pad-9,Y(k)+4,String(k),gray,'end',11);
  }
  for(let [j,t] of o.xticks)
    q+=text(X(j),bot+22,t,gray,j===o.xmax?'end':j===o.xmin?'start':'middle',w<410?10:11);
  if(o.ref!==undefined) {
    q+=line(pad,Y(o.ref),end,Y(o.ref),orange,1.5,'5 5');
    q+=text(end-4,Y(o.ref)-7,o.ref+' kW limit',orange,'end',11,650);
  }
  if(o.xunit)q+=text(end,21,o.xunit,gray,'end',11,600);
  for(let path of o.series) {
    const a=path.points.map(([x,y])=>X(x).toFixed(2)+','+Y(y).toFixed(2));
    let d='M'+a.join(' L');
    if(path.step)d='M'+a[0]+path.points.slice(1).map(([x,y])=>' H'+X(x)+' V'+Y(y)).join('');
    q+='<path d="'+d+'" fill="none" stroke="'+path.c+'" stroke-width="'+(path.sw||2.5)+'" stroke-dasharray="'+(path.dash||'')+'" stroke-linecap="round" stroke-linejoin="round"/>';
    path.points.forEach(([x,y],i)=>{
      if (path.dots||i===path.focus) {
        const r=i===path.focus?5.5:3.5;
        q+='<circle cx="'+X(x)+'" cy="'+Y(y)+'" r="'+r+'" fill="'+path.c+'" stroke="white" stroke-width="1.3"><title>'+x.toFixed(2)+' · '+y.toFixed(2)+'</title></circle>';
        if(i===path.focus)q+='<circle cx="'+X(x)+'" cy="'+Y(y)+'" r="9" fill="none" stroke="'+path.c+'" stroke-width="1.3"/>';
      }
    });
  }
  el.innerHTML=q;
}
function selectValue(v) {
  $('tools').querySelectorAll('button').forEach(el=>el.setAttribute('aria-pressed',+el.dataset.value===v));
}
function paint() {
  if(mode==='home') {
    const a=simulate(data.dusk,state), b=simulate(data.price_only,state),s=state.start,z=s+state.span;
    $('vstart').textContent=clock(s);$('vspan').textContent=state.span/2+' h';
    $('vfrac').textContent=state.frac+'%';$('vsolar').textContent=state.solar+'%';
    badge(s===39&&state.span===8&&state.frac===40&&state.solar===100?'Native match':'What-if replay');
    $('chartTitle').textContent='Stored energy · kWh';
    legend([['FourHours',''],['Price only','base'],['Outage','window']]);
    const start=Math.max(0,s-13),finish=Math.min(95,Math.max(z+7,start+28));
    const pts=x=>x.out.slice(start,finish+1).map(d=>[d.step,d.entry]);
    const n=$('wrap').clientWidth<440?4:6;
    let ticks=Array.from({length:n+1},(_,i)=>Math.round(start+(finish-start)*i/n)).map(x=>[x,clock(x)]);
    chart({xmin:start,xmax:finish,min:0,max:5,xticks:ticks,yticks:[0,1,2,3,4,5],shade:[s,z],
      series:[{points:pts(b),c:orange,dash:'6 5',focus:s-start},{points:pts(a),c:sea,focus:s-start,sw:3}],
      alt:'Battery energy. FourHours enters at '+a.entry.toFixed(2)+' kWh and price only at '+b.entry.toFixed(2)+' kWh.'});
    let diff=b.loss-a.loss;
    $('note').textContent='At '+clock(s)+', FourHours holds '+a.entry.toFixed(2)+' kWh and price-only holds '+b.entry.toFixed(2)+' kWh. '+
      (Math.abs(diff)<.005?'Both leave the same shortfall.':'FourHours leaves '+Math.abs(diff).toFixed(1)+' Wh '+(diff>0?'less':'more')+' demand unserved.')+
      (z>48?' The outage crosses midnight.':'');
    let cover=a.first<0?state.span/2:(a.first-s)/2;
    cards([['FourHours shortfall',fmt(a.loss,1)+' Wh','Across the selected interruption'],
      ['Price-only shortfall',fmt(b.loss,1)+' Wh','Same load and initial battery'],
      ['Continuous full service',cover+' h',a.first<0?'All critical demand served':'First partial interval starts at '+clock(a.first)]]);
    exportRows=[...a.out.map(v=>({policy:'FourHours',...v})),...b.out.map(v=>({policy:'price_only',...v}))];
  } else if(mode==='feeder') {
    const cap=state.limit, rows=data.community.filter(r=>r.ceiling_kw===cap),loose=data.community.filter(r=>r.ceiling_kw===30);
    selectValue(cap);
    const peak=Math.max(...rows.map(r=>r.power_kw)),count=rows.filter(r=>r.infeasible_kw>1e-8).length,clip=rows.filter(r=>r.share<.99999999).length;
    $('chartTitle').textContent='Aggregate import · kW';badge(count?'Overload':'Within limit',count>0);
    legend([['Selected limit',''],['Loose limit','base'],['Grid off','window']]);
    const pts=x=>x.map((r,i)=>[i,r.power_kw]).concat([[96,x[x.length-1].power_kw]]);
    const low=Math.min(...loose.map(r=>r.power_kw),...rows.map(r=>r.power_kw));
    const min=5*Math.floor(low/5),ys=[];
    for(let i=min;i<=30;i+=5)ys.push(i);
    chart({xmin:0,xmax:96,min,max:32,xticks:[[0,'Day 1'],[24,'Noon'],[48,'Day 2'],[72,'Noon'],[96,'End']],
      yticks:ys,shade:[39,47],ref:cap,series:[{points:pts(loose),step:true,c:orange,dash:'4 4'},{points:pts(rows),step:true,c:sea}],
      alt:'Import ceiling of '+cap+' kilowatts. The peak is '+peak.toFixed(2)+' kilowatts.'});
    $('note').textContent=count?'Even with grid charging disabled, remaining demand exceeds the ceiling in '+count+' half-hours.':
      clip?'Charging was throttled in '+clip+' half-hours. The peak stayed within '+cap+' kW.':'The 30 kW setting permits every request.';
    cards([['Peak net import',fmt(peak)+' kW','Over two simulated days'],['Limited intervals',clip+' / 96','Grid charging scaled down'],
           ['Infeasible intervals',count+' / 96','Residual load above the ceiling']]);exportRows=rows;
  } else {
    const bud=state.budget;selectValue(bud);
    const sub=k=>data.frontier.filter(r=>r.family===k).sort((a,b)=>a.budget_pct-b.budget_pct);
    const i=sub('clock').findIndex(r=>r.budget_pct===bud),c=sub('clock')[i],f=sub('fixed')[i],adj=100*(1-c.test_unmet_wh/f.test_unmet_wh);
    $('chartTitle').textContent='Mean shortfall · Wh';badge(bud+'% allowance');
    legend([['FourHours',''],['Tuned fixed','base'],['Clock-blind risk','flat']]);
    let series=[['fixed',orange],['flat',blue],['clock',sea]].map(([k,color])=>({c:color,
      points:sub(k).map(r=>[r.test_bill_aud,r.test_unmet_wh]),dots:true,focus:i,dash:k==='flat'?'5 4':''}));
    chart({xmin:1020,xmax:1155,min:20,max:165,xticks:[[1020,'1,020'],[1065,'1,065'],[1110,'1,110'],[1155,'1,155']],
      yticks:[25,50,75,100,125,150],series,xunit:'Annual bill per home (AUD)',alt:'Annual variable cost versus mean shortfall for five allowances.'});
    let ci=data.paired_intervals.find(x=>x.comparator==='fixed_020');
    $('note').textContent='FourHours leaves '+fmt(c.test_unmet_wh)+' Wh unserved versus '+fmt(f.test_unmet_wh)+' Wh for a tuned fixed reserve.'+
      (bud===2?' The paired household 95% interval for the reduction is '+ci.reduction_pct_lo.toFixed(1)+'% to '+ci.reduction_pct_hi.toFixed(1)+'%.':
       ' The two policies used the same calibration allowance. Test costs reflect the next year.');
    cards([['Mean shortfall reduction',adj.toFixed(1)+'%','Relative to the tuned fixed reserve'],
      ['Annual bill difference',signed(c.test_bill_aud-f.test_bill_aud)+' AUD','FourHours minus tuned fixed'],
      ['Fully served windows',fmt(c.test_intact_pct)+'%',signed(c.test_intact_pct-f.test_intact_pct)+' percentage points vs. fixed']]);
    exportRows=data.frontier.filter(r=>r.budget_pct===bud);
  }
}
$('export').onclick=()=>{
  const keys=Object.keys(exportRows[0]),format=v=>typeof v==='number'?Number(v.toFixed(9)):v;
  const lines=[keys.join(','),...exportRows.map(r=>keys.map(k=>format(r[k])).join(','))];
  const url=URL.createObjectURL(new Blob([lines.join('\n')+'\n'],{type:'text/csv;charset=utf-8'}));
  let a=document.createElement('a');a.href=url;a.download='FourHours-'+mode+'.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);
};
document.querySelectorAll('nav button').forEach(el=>el.onclick=()=>setMode(el.dataset.view));
$('reset').onclick=()=>setMode(mode);
window.addEventListener('resize',()=>{if(!busy){busy=true;requestAnimationFrame(()=>{paint();busy=false})}});
try{verifyDefault(data);setMode('home')}catch(e){$('title').textContent='Replay check failed';$('lead').textContent=e.message;throw e}
