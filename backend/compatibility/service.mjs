// Accept only known catalog values. Never forward request headers or log bodies.
export function handler(pool, brands) {
  let until=0, count=0;
  return async request => {
    const reply=(status)=>Response.json({ok:status===200},{status});
    if(new URL(request.url).pathname!=='/report'||request.method!=='POST')return reply(404);
    const length=Number(request.headers.get('content-length'));
    if(!length || length>512 || !request.headers.get('content-type')?.startsWith('application/json'))return reply(400);
    const now=Date.now();
    if(now>=until){until=now+60000;count=0;}
    if(++count>120)return reply(429);
    let body;
    try {body=await request.json();} catch {return reply(400);}
    if(!body || Object.keys(body).length!==4)return reply(400);
    const {kind,brand,route,result}=body;
    if(typeof kind!=='string'||!Object.hasOwn(brands,kind)||
       !brands[kind].includes(brand)||!['Phone','Hub'].includes(route)||
       !['Worked','No match'].includes(result))return reply(400);
    try {
      await pool.query(`insert into airtrol_private.compatibility(kind,brand,route,result)
        values ($1,$2,$3,$4) on conflict(kind,brand,route,result) do update
        set reports = airtrol_private.compatibility.reports + 1`,[kind,brand,route,result]);
      return reply(200);
    } catch {return reply(503);}
  };
}
