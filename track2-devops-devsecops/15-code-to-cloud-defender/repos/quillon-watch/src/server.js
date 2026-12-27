const http = require('node:http');
const url = require('node:url');
const { search } = require('./search');

module.exports = http.createServer((req, res) => {
  const { pathname, query } = url.parse(req.url, true);
  res.setHeader('Content-Type', 'application/json');
  if (pathname !== '/search') { res.end(JSON.stringify({ service: 'quillon-watch' })); return; }
  try { res.end(JSON.stringify(search(query.q))); } catch { res.statusCode = 400; res.end('{"error":"bad search"}'); }
});
