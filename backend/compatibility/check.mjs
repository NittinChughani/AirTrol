import {test} from 'node:test';
import assert from 'node:assert/strict';
import {handler} from './service.mjs';
import brands from './brands.json' with {type:'json'};

test('accept only catalog values and store one aggregate without caller identity', async()=>{
  const rows=[];
  const fetch=handler({query:async (_,values)=>rows.push(values)},brands);
  const post=body=>{
    const raw=JSON.stringify(body);
    return fetch(new Request('https://example.org/report',{method:'POST',
      headers:{'content-length':String(Buffer.byteLength(raw)),'content-type':'application/json'},body:raw}));
  };
  const valid={kind:'TV',brand:'LG',route:'Phone',result:'Worked'};
  for(const invalid of [null,{}, {...valid,brand:'Private name'}, {...valid,kind:'__proto__'},
    {...valid,secret:'never stored'},{...valid,result:'Other'}]){
    assert.equal((await post(invalid)).status,400);
  }
  assert.equal((await post(valid)).status,200);
  assert.deepEqual(rows,[['TV','LG','Phone','Worked']]);
});
