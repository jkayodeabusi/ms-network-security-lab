// One folder, three services. The app setting ROLE decides which one this is.
require('./telemetry.js');
const http = require('node:http');
const { version } = require('./version.json');
const role = process.env.ROLE || 'shop'; const seats = require('./seats.js');
if (role === 'mailer') require('./mailer.js').start();
const wait = (ms) => new Promise((r) => { setTimeout(r, ms); });
http.createServer(async (q, r) => {
  const say = (code, body) => { r.writeHead(code, { 'content-type': 'application/json' }); r.end(JSON.stringify(body)); };
  try {
    const u = new URL(q.url, 'http://x');
    if (u.pathname === '/version') return say(200, { role, version });
    if (role === 'seats') { const a = seats.answer(q.url); if (a === undefined) return say(404, {}); await wait(seats.delay(q.url)); return say(200, a); }
    if (role === 'shop') {
      const { call } = require('./call.js');
      if (u.pathname.startsWith('/show/')) return say(200, await require('./shop.js').page(u.pathname.slice(6), call));
      if (u.pathname === '/hold' && q.method === 'POST') return say(200, await call(q.url, 'POST'));
      if (u.pathname === '/holds') return say(200, await call('/holds'));
    }
    return say(u.pathname === '/' ? 200 : 404, { role });
  } catch (e) { return say(500, { error: e.message }); }
}).listen(process.env.PORT || 8080);
