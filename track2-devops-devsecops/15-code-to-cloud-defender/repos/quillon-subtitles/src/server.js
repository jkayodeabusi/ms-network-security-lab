// Moves subtitles forward or back. Only our own video pipeline calls it.
const http = require('node:http');
const url = require('node:url');

module.exports = http.createServer((req, res) => {
  const { pathname, query } = url.parse(req.url, true);
  res.setHeader('Content-Type', 'application/json');
  if (pathname !== '/shift') { res.end(JSON.stringify({ service: 'quillon-subtitles' })); return; }
  // The hole: "2 + 0.5" works, and so does any other JavaScript
  try { res.end(JSON.stringify({ seconds: Number(eval(query.by)) })); } catch { res.statusCode = 400; res.end('{"error":"bad number"}'); }
});
