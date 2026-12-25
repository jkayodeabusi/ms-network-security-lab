// A small allowlist proxy: the stand-in for GitHub's agent firewall. A host and its subdomains pass, everything else gets 403.
import http from 'node:http';
import net from 'node:net';
import { appendFileSync, readFileSync } from 'node:fs';
const [, , listFile, logFile, mode = 'on'] = process.argv;
const list = readFileSync(listFile, 'utf8').split(/\r?\n/).map((l) => l.trim()).filter((l) => l && !l.startsWith('#'));
const ok = (h) => mode === 'off' || list.some((x) => h === x || h.endsWith('.' + x));
const note = (v, h) => appendFileSync(logFile, `${v} ${h}\n`);
const s = http.createServer((q, r) => { const h = (() => { try { return new URL(q.url).hostname; } catch { return '?'; } })(); note('BLOCKED', `${h} (plain http)`); r.writeHead(403); r.end('blocked by the firewall\n'); });
s.on('connect', (q, c, head) => {
  const [h, port] = q.url.split(':'); c.on('error', () => {});
  if (!ok(h) || port !== '443') { note('BLOCKED', h); c.end('HTTP/1.1 403 Forbidden\r\n\r\n'); return; }
  note('LET OUT', h);
  const up = net.connect(443, h, () => { c.write('HTTP/1.1 200 Connection Established\r\n\r\n'); up.write(head); up.pipe(c); c.pipe(up); });
  up.on('error', () => c.destroy());
});
s.listen(8899, '127.0.0.1', () => console.log(`firewall ${mode}: ${list.join(', ')}`));
