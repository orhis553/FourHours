// Run with node tests/check_replay.js. No browser or third-party package required.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {simulate,verifyDefault} = require('../demo/engine.js');
const html = fs.readFileSync(path.join(__dirname,'../demo/replay.html'),'utf8');
const data = JSON.parse(html.split('<script id="data" type="application/json">')[1].split('</script>')[0]);
const err = verifyDefault(data);
let count=0, maxBalance=0;
for (const trace of [data.dusk,data.price_only]) {
  for (let start=0; start<48; start++) {
    for (let span=2; span<=24; span++) {
      for (let frac of [10,25,40,70,100]) for (let solar of [0,35,75,100,150]) {
        const p=simulate(trace,{start,span,frac,solar});
        assert.equal(p.out.length,96);
        let n=0;
        for (const y of p.out) {
          assert(y.next >= 0 && y.next<=5 && Math.abs(y.flow) <= 1.25+1e-10);
          const balance = y.load-y.pv+y.flow-y.grid-y.loss+y.spill;
          maxBalance=Math.max(maxBalance,Math.abs(balance));
          if (!y.online) { n++; assert.equal(y.grid,0); }
          else { assert.equal(y.spill,0); assert.equal(y.loss,0); }
        }
        assert.equal(n,span); assert(Number.isFinite(p.loss) && p.loss>=0);
        count++;
      }
    }
  }
}
assert(maxBalance<1e-9 && count===55200);
console.log('PASS',count,'offline scenarios. Max AC residual',maxBalance,'kWh. Max native gap',err,'kWh.');
