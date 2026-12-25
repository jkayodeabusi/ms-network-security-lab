// One call to another service. Plain http, so the trace follows it.
const https = require('node:https');
const agent = new https.Agent({ keepAlive: true });
exports.call = (path, method = 'GET') => new Promise((ok, no) => {
  https.request(`${process.env.SEATS_URL}${path}`, { method, agent }, (r) => {
    let b = ''; r.on('data', (d) => { b += d; }); r.on('end', () => (r.statusCode === 200 ? ok(JSON.parse(b)) : no(new Error(`seats answered ${r.statusCode}`))));
  }).on('error', no).end();
});
