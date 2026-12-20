"use strict";
// Independent offline replay of the Simulink demonstration.
// Energy is in interval kWh. Positive AC flow charges the battery.
function simulate(rows, s) {
  let e=2.2, loss=0, out=[], first=-1;
  rows.forEach((v,i)=>{
    const online=i<s.start || i>=s.start+s.span;
    const demand=v.load*(online?1:s.frac/100), pv=v.pv*s.solar/100, net=demand-pv;
    const buy=online?v.buy:0, hold=online?v.hold:0, solar=online?v.solar:5;
    const charge=Math.max(0,(buy-e)/.95,Math.min(-net,(solar-e)/.95));
    const discharge=Math.max(0,Math.min(net,(e-hold)*.95));
    const flow=Math.min(1.25,(5-e)/.95,Math.max(-1.25,-e*.95,charge-discharge));
    const next=Math.min(5,Math.max(0,e+Math.max(0,flow)*.95+Math.min(0,flow)/.95));
    const miss=online?0:Math.max(0,net+flow);
    if (miss>1e-8 && first<0) first=i;
    out.push({step:i,entry:e,next,online:+online,load:demand,pv,flow,
              grid:online?net+flow:0,loss:miss,spill:online?0:Math.max(0,-net-flow)});
    loss+=miss;e=next;
  });
  return {out, loss:loss*1000, first, entry:out[s.start].entry};
}
function verifyDefault(data) {
  const s={start:39,span:8,frac:40,solar:100};
  let err=0;
  for (const trace of [data.dusk,data.price_only]) {
    let run=simulate(trace,s);
    trace.forEach((v,i)=>{
      for (let k of ['entry','next','flow','grid','loss','spill'])
        err=Math.max(err,Math.abs(run.out[i][k]-v[k==='flow'?'charge':k]));
    });
  }
  if (!(err<1e-8))throw Error('Default replay did not match the native Simulink exports.');
  return err;
}
if (typeof module!=='undefined') module.exports={simulate,verifyDefault};
