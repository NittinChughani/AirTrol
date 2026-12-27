import test from 'node:test';
import assert from 'node:assert/strict';
import service from './index.mjs';
const auth='https://ep-cool-block-bi7jeond.neonauth.c-5.ap-southeast-1.aws.neon.tech/neondb/auth';
const origin='https://br-late-grass-bisuhryh-google.compute.c-5.ap-southeast-1.aws.neon.tech';
const callbackURL=origin+'/return?state='+'a'.repeat(48);
test('Reject incomplete callbacks and ignore caller-provided destinations',async()=>{
  const rejected=service.fetch(new Request(origin+'/return'));
  assert.equal(rejected.status,400);
  const response=service.fetch(new Request(callbackURL+'&redirect=https://example.org&neon_auth_session_verifier=test%22'));
  assert.equal(response.headers.get('Cache-Control'),'no-store');
  const html=await response.text();
  assert.match(html,/com.nittinchughani.airtrol:\/\/auth\/return/);
  assert.doesNotMatch(html,/example.org/);
  assert.match(html,/verifier=test%22/);
});
test('Live callback and OAuth entry issue a native session challenge without signing in',async()=>{
  const page=await fetch(callbackURL+'&neon_auth_session_verifier=test');
  assert.equal(page.status,200);
  assert.match(await page.text(),/verifier=test/);
  const res=await fetch(auth+'/sign-in/social',{method:'POST',headers:{Origin:origin,'Content-Type':'application/json'},body:JSON.stringify({provider:'google',callbackURL,disableRedirect:true}),redirect:'manual'});
  assert.equal(res.status,200);
  assert.ok(res.headers.getSetCookie().some(s=>s.startsWith('__Secure-neon-auth.session_challenge=')));
  const link=new URL((await res.json()).url);
  assert.equal(link.origin,new URL(auth).origin);
  const redirect=await fetch(link,{redirect:'manual'});
  const dest=new URL(redirect.headers.get('location'));
  console.log('OAuth redirect origin',dest.origin);
  assert.equal(dest.origin,'https://accounts.google.com');
  assert.match(dest.searchParams.get('client_id') ?? '', /^138226679847-/);
  assert.equal(dest.searchParams.get('redirect_uri'),auth+'/callback/google');
});

test('A placeholder cannot produce a mobile session', async () => {
  const res = await fetch(auth+'/sign-in/social', {
    method:'POST', headers:{Origin:origin,'Content-Type':'application/json'},
    body:JSON.stringify({provider:'google',idToken:{token:'not-a-google-token'}}),
    redirect:'manual',
  });
  const body = await res.json();
  const cookies = res.headers.getSetCookie().map(item=>item.split('=')[0]);
  console.log('Mobile response contract', res.status, Object.keys(body ?? {}), cookies);
  assert.ok(!cookies.some(name=>name.endsWith('.session_token')));
  assert.ok(!body?.user && !body?.token);
});
