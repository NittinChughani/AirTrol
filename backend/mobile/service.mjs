import {createHash,randomBytes} from 'node:crypto';
import {jwtVerify} from 'jose';

const digest = value => createHash('sha256').update(value).digest('hex');
const result = (body,status=200) => Response.json(body,{status,
  headers:{'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
const failure = (error,status) => result({error},status);

async function parse(request,limit) {
  if (!request.headers.get('content-type')?.startsWith('application/json')) return null;
  const chunks=[];
  let size=0;
  for await (const part of request.body ?? []) {
    if ((size+=part.length)>limit) return null;
    chunks.push(part);
  }
  try { return JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch { return null; }
}

export function service(pool,keys,audience) {
  async function handle(request) {
    const path=new URL(request.url).pathname;
    if(request.method!=='POST') return failure('METHOD',405);
    if(path==='/google') {
      if(!audience) return failure('CONFIG',503);
      const body=await parse(request,12000);
      if(typeof body?.token!=='string') return failure('MISSING_TOKEN',400);
      let identity;
      try {
        const {payload}=await jwtVerify(body.token,keys,{
          issuer:['https://accounts.google.com','accounts.google.com'],
          audience, algorithms:['RS256'], requiredClaims:['exp','iat','sub','email'],
          clockTolerance:10, maxTokenAge:'65m'
        });
        identity=payload;
      } catch(e) {
        if(e.code==='ERR_JWKS_TIMEOUT' || !e.code?.startsWith('ERR_J')) {
          return failure('KEYS_UNAVAILABLE',503);
        }
        return failure('GOOGLE_TOKEN',401);
      }
      const {sub,email,name,email_verified:verified}=identity;
      if(typeof sub!=='string'|| !/^[0-9]{1,64}$/.test(sub) ||
         typeof email!=='string' || !email || verified!==true) return failure('UNVERIFIED',403);
      const token=randomBytes(32).toString('base64url');
      const {rows}=await pool.query(`
        with profile as (
          insert into airtrol_private.google_profiles(subject,email,display_name) values($1,$2,$3)
          on conflict(subject) do update set email=excluded.email returning *
        ), issued as (
          insert into airtrol_private.mobile_sessions(digest,subject) select $4,subject from profile returning expires
        ), expired as (delete from airtrol_private.mobile_sessions where expires<=now())
        select email,display_name as name,expires from profile,issued`,
        [sub,email,(typeof name==='string'&&name.trim()||email.split('@')[0]).slice(0,60),digest(token)]);
      return result({...rows[0],token});
    }
    const bearer=/^Bearer ([A-Za-z0-9_-]{43})$/.exec(request.headers.get('authorization')??'');
    if(!bearer) return failure('SESSION',401);
    const hash=digest(bearer[1]);
    if(path==='/logout') {
      await pool.query('delete from airtrol_private.mobile_sessions where digest=$1',[hash]);
      return result({ok:true});
    }
    const {rows:[user]}=await pool.query(`
      select p.subject,p.email,p.display_name as name,s.expires
      from airtrol_private.mobile_sessions s join airtrol_private.google_profiles p using(subject)
      where digest=$1 and expires>now()`,[hash]);
    if(!user) return failure('SESSION',401);
    if(path==='/session') return result({name:user.name,email:user.email,expires:user.expires});
    const body=await parse(request,520000);
    if(path==='/name') {
      if(typeof body?.name!=='string'||!body.name.trim()||body.name.length>60) return failure('INVALID_NAME',400);
      await pool.query('update airtrol_private.google_profiles set display_name=$1 where subject=$2',
        [body.name.trim(),user.subject]);
      return result({ok:true});
    }
    if(path==='/library' && typeof body?.action==='string') {
      const {rows:[row]}=await pool.query('select airtrol_private.mobile_library($1,$2,$3,$4) as value',
        ['google:'+user.subject,body.action,body.payload??null,body.invitation??null]);
      return result(row.value);
    }
    return failure('INVALID_REQUEST',400);
  }
  return {async fetch(request) {
    try {return await handle(request);}
    catch(e) {
      if(['P0001','22P02'].includes(e.code)) return failure('INVALID_REQUEST',400);
      return failure('UNAVAILABLE',503);
    }
  }};
}
