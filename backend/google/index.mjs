// Native OAuth return only. The matching session challenge never leaves the phone.
export default {
  fetch(request) {
    const {pathname,searchParams:q} = new URL(request.url);
    const headers = {
      'Cache-Control':'no-store', 'Referrer-Policy':'no-referrer',
      'Content-Security-Policy':"default-src 'none'; frame-ancestors 'none'; base-uri 'none'",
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
    return new Response(`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><title>AirTrol</title><h2>AirTrol</h2><p><a href="${href}">Return to AirTrol</a></p>`,{headers:{...headers,'Content-Type':'text/html; charset=utf-8'}});
  },
};
