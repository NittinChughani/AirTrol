import test from 'node:test';
import {randomBytes} from 'node:crypto';
import assert from 'node:assert/strict';
import pg from 'pg';
import {SignJWT,generateKeyPair} from 'jose';
import {service} from './service.mjs';

test('Verified Google identity, private backup, restore, rename, expiry and logout',async t=>{
  const db=new pg.Pool({connectionString:process.env.DATABASE_URL});
  t.after(()=>db.end());
  const pair=await generateKeyPair('RS256');
  const app=service(db,pair.publicKey,'demo');
  async function call(path,body={},token=''){
    const r=await app.fetch(new Request('https://example.test/'+path,{method:'POST',
      headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify(body)}));
    return {status:r.status,...await r.json()};
  }
  async function login(claims={}) {
    const token=await new SignJWT({sub:'123',email:'test@example.invalid',email_verified:true,
      aud:'demo',iss:'https://accounts.google.com',exp:Math.floor(Date.now()/1000)+120,...claims})
      .setProtectedHeader({alg:'RS256'}).setIssuedAt().sign(pair.privateKey);
    return call('google',{token});
  }
  for(const invalid of [{iss:'https://example.invalid'},{aud:'other'},{exp:1}])
    assert.equal((await login(invalid)).status,401);
  assert.equal((await login({email_verified:false})).status,403);
  assert.equal((await call('google',{token:'invalid'})).status,401);
  const a=await login(), b=await login({sub:'456'});
  assert.equal(a.status,200);
  assert.equal((await call('session',{},a.token)).email,a.email);
  assert.equal((await call('name',{name:'Test profile'},a.token)).status,200);
  assert.equal((await call('session',{},a.token)).name,'Test profile');
  const payload={devices:[{name:'TV'}]};
  assert.equal((await call('library',{action:'save',payload},a.token)).status,200);
  assert.equal((await call('library',{action:'save',payload:{key:'disallowed'}},a.token)).status,400);
  assert.equal((await call('library',{action:'restore'},b.token)).devices,undefined);
  assert.deepEqual((await call('library',{action:'restore'},a.token)).devices,payload.devices);
  assert.equal((await call('logout',{},a.token)).status,200);
  assert.equal((await call('session',{},a.token)).status,401);
  await db.query("update airtrol_private.mobile_sessions set expires=now() where subject='456'");
  assert.equal((await call('session',{},b.token)).status,401);
});

test('Deployed service can query sessions and reach Google signing keys',async()=>{
  const url='https://br-late-grass-bisuhryh-mobile.compute.c-5.ap-southeast-1.aws.neon.tech/';
  const headers={'Content-Type':'application/json',Authorization:'Bearer '+randomBytes(32).toString('base64url')};
  // Revoking a random nonexistent token is idempotent. A proxy stripping
  // Authorization would return 401 here even with a functioning database.
  const revoke=await fetch(url+'logout',{method:'POST',headers,body:'{}'});
  assert.equal(revoke.status,200);
  assert.equal((await revoke.json()).ok,true);
  const session=await fetch(url+'session',{method:'POST',headers,body:'{}'});
  assert.equal(session.status,401);
  assert.equal((await session.json()).error,'SESSION');
  const pair=await generateKeyPair('RS256');
  const token=await new SignJWT({}).setProtectedHeader({alg:'RS256',kid:'test'}).sign(pair.privateKey);
  const exchange=await fetch(url+'google',{method:'POST',headers,body:JSON.stringify({token})});
  assert.equal(exchange.status,401);
  assert.equal((await exchange.json()).error,'GOOGLE_TOKEN');
});
