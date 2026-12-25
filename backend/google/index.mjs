// Native OAuth return only. The matching session challenge never leaves the phone.
export default {
  fetch(request) {
    const {pathname,searchParams:q} = new URL(request.url);
    const headers = {
      'Cache-Control':'no-store', 'Referrer-Policy':'no-referrer',
      'Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'",
      'X-Content-Type-Options':'nosniff'
    };
    const state = q.get('state');
    if (request.method !== 'GET' || pathname !== '/return' ||
        !/^[a-f0-9]{48}$/.test(state ?? '')) {
      return new Response('Invalid sign-in return.', {status:400,headers});
    }
    const back = new URL('com.nittinchughani.airtrol://auth/return');
    back.searchParams.set('state',state);
    const verifier = q.get('neon_auth_session_verifier');
    if (verifier && verifier.length <= 4096 && !q.has('error')) back.searchParams.set('verifier',verifier);
    const href=back.href.replaceAll('&','&amp;');
    return new Response(`<!doctype html><html lang="en"><meta charset="utf-8">
      <meta name="viewport" content="width=device-width,initial-scale=1">
      <title>AirTrol</title>
      <style>
        body{background:#171714;color:#f3efe5;font:17px/1.5 system-ui;margin:0;min-height:100svh;display:grid;place-items:center}
        main{max-width:21rem;padding:2rem;text-align:center}
        h1{letter-spacing:-.06em;margin:0}
        p{color:#c4c1b9;margin:.75rem 0 2rem}
        a{display:block;background:#f15b3d;color:#171714;text-decoration:none;font-weight:650;border-radius:2rem;padding:.9rem 2rem}
      </style><main><h1>AirTrol</h1>
      <p>${back.searchParams.has('verifier') ? 'Return to the app to finish signing in.' : 'Sign-in was interrupted. Return to the app to try again.'}</p>
      <a href="${href}">Return to AirTrol</a></main></html>`,{headers:{...headers,'Content-Type':'text/html; charset=utf-8'}});
  },
};
