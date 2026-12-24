// T2·09 · Real npm, two tiny registries on this machine, packages made here. Nothing is downloaded.   node --test tests/
//   "view"    knows only what was approved (it plays the feed's @Release view, read by a Feed Reader)
//   "public"  knows that and one more package, which somebody published after an assistant made its name up
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { spawnSync, execFileSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Worker } from 'node:worker_threads';
import { judge } from '../scripts/judge-package.mjs';

const lab = fileURLToPath(new URL('..', import.meta.url));
const dir = mkdtempSync(join(tmpdir(), 't209-'));
const npmCli = [join(dirname(process.execPath), 'node_modules/npm/bin/npm-cli.js'), join(dirname(process.execPath), '../lib/node_modules/npm/bin/npm-cli.js')].find(existsSync);
const npm = (cwd, ...a) => spawnSync(process.execPath, [npmCli, ...a, '--no-audit', '--no-fund', '--ignore-scripts', '--cache', join(dir, 'cache'), '--userconfig', join(dir, 'none'), '--fetch-retries=0'], { cwd, encoding: 'utf8' });
const sri = (b) => 'sha512-' + createHash('sha512').update(b).digest('base64');
const pkgs = {};
function make(name, version) {
  const d = join(dir, 'src', name.replace('/', '-')); mkdirSync(d, { recursive: true });
  if (name === '@orrin/dose-units') cpSync(join(lab, 'packages/dose-units'), d, { recursive: true });
  else { writeFileSync(join(d, 'package.json'), JSON.stringify({ name, version })); writeFileSync(join(d, 'index.js'), 'module.exports = 1;\n'); }
  const r = npm(d, 'pack', '--json'); assert.equal(r.status, 0, r.stderr);
  pkgs[name] = { version, bytes: readFileSync(join(d, JSON.parse(r.stdout)[0].filename)) };
}
let worker, base;
before(async () => {
  make('@orrin/dose-units', '1.2.0'); make('approved-lib', '7.8.6'); make('made-up-by-ai', '1.0.0');
  // npm runs with spawnSync, which blocks this thread. So the registries live in a worker
  worker = new Worker(`const { workerData, parentPort } = require('node:worker_threads'); const { createServer } = require('node:http');
    const s = createServer((q, r) => { const [, reg, ...rest] = decodeURIComponent(q.url).split('/'); const tgz = rest.at(-1).endsWith('.tgz'); const name = (tgz ? rest.slice(0, -2) : rest).join('/');
      const p = workerData[name]; if (!p || (reg === 'view' && name === 'made-up-by-ai')) { r.writeHead(404, { 'content-type': 'application/json' }); return r.end('{"error":"not found"}'); }
      if (tgz) return r.end(Buffer.from(p.bytes));
      r.setHeader('content-type', 'application/json'); r.end(JSON.stringify({ name, 'dist-tags': { latest: p.version }, versions: { [p.version]: { name, version: p.version, dist: { integrity: p.sri, tarball: 'http://' + q.headers.host + '/' + reg + '/' + name + '/-/p.tgz' } } } })); });
    s.listen(0, '127.0.0.1', () => parentPort.postMessage(s.address().port));`, { eval: true, workerData: Object.fromEntries(Object.entries(pkgs).map(([k, v]) => [k, { ...v, sri: sri(v.bytes) }])) });
  base = await new Promise((r) => worker.once('message', (p) => r(`http://127.0.0.1:${p}`)));
});
after(() => worker.terminate());
let n = 0;
function app(registry) { const d = join(dir, `app${++n}`); mkdirSync(d); writeFileSync(join(d, 'package.json'), JSON.stringify({ name: 'app', version: '0.0.0', private: true, dependencies: { '@orrin/dose-units': '1.2.0', 'approved-lib': '7.8.6' } })); writeFileSync(join(d, '.npmrc'), `registry=${base}/${registry}/\nomit-lockfile-registry-resolved=true\n`); return d; }

test('approved packages install from the view', () => { const r = npm(app('view'), 'install'); assert.equal(r.status, 0, r.stderr); });
test('the made-up package: the view answers 404', () => { const r = npm(app('view'), 'install', 'made-up-by-ai'); assert.notEqual(r.status, 0); assert.match(r.stderr, /E404/); });
test('break-it: one line in .npmrc and it installs', () => { const d = app('public'); assert.equal(npm(d, 'install', 'made-up-by-ai').status, 0); assert.ok(existsSync(join(d, 'node_modules/made-up-by-ai'))); });
test('the lockfile keeps fingerprints, not addresses', () => { const d = app('view'); npm(d, 'install'); const l = readFileSync(join(d, 'package-lock.json'), 'utf8'); assert.match(l, /sha512-/); assert.doesNotMatch(l, /127\.0\.0\.1/); });
test('npm ci refuses a package whose bytes changed', () => {
  const d = app('view'); npm(d, 'install'); const f = join(d, 'package-lock.json'); const l = JSON.parse(readFileSync(f)); l.packages['node_modules/approved-lib'].integrity = sri(Buffer.from('other bytes'));
  writeFileSync(f, JSON.stringify(l)); const r = npm(d, 'ci', '--prefer-online'); assert.notEqual(r.status, 0); assert.match(r.stderr, /EINTEGRITY/);
});
test('npm ci refuses a package.json that the lockfile does not know', () => { const d = app('view'); npm(d, 'install'); const f = join(d, 'package.json'); const p = JSON.parse(readFileSync(f)); p.dependencies['made-up-by-ai'] = '1.0.0'; writeFileSync(f, JSON.stringify(p)); assert.notEqual(npm(d, 'ci').status, 0); });

const now = Date.parse('2026-12-24'); const doc = (o = {}, t = {}) => ({ time: { created: '2011-02-12', '1.0.0': '2026-11-01', ...t }, versions: { '1.0.0': { repository: { url: 'x' }, ...o } } });
test('the questions: old enough, has a source, runs nothing', () => assert.equal(judge(doc(), '1.0.0', now).ok, true));
test('the questions say no, with a reason', () => {
  assert.match(judge(null, '1.0.0', now).reasons[0], /does not exist/); assert.match(judge(doc({}, { '1.0.0': '2026-12-22' }), '1.0.0', now).reasons[0], /2 days old/);
  assert.match(judge(doc({}, { created: '2026-12-01' }), '1.0.0', now).reasons[0], /package is 23 days old/); assert.match(judge(doc({ scripts: { postinstall: 'x' } }), '1.0.0', now).reasons[0], /postinstall/);
  assert.match(judge(doc({ deprecated: 'use something else' }), '1.0.0', now).reasons[0], /deprecated/);
});
test('the product itself: tests, build, and one changed byte', () => {
  const d = join(dir, 'product'); cpSync(join(lab, 'repos/orrin-pump-console'), d, { recursive: true }); const m = join(d, 'node_modules');
  cpSync(join(lab, 'packages/dose-units'), join(m, '@orrin/dose-units'), { recursive: true }); cpSync(join(dirname(npmCli), '../node_modules/semver'), join(m, 'semver'), { recursive: true });
  const env = { ...process.env }; delete env.NODE_TEST_CONTEXT;
  execFileSync(process.execPath, ['--test', 'src/console.test.js'], { cwd: d, env }); execFileSync(process.execPath, ['scripts/build.mjs', '2026.12.24-1'], { cwd: d, env });
  const f = readFileSync(join(d, 'dist/build.json')); assert.match(f.toString(), /2026\.12\.24-1/); assert.notEqual(sri(f), sri(Buffer.concat([f, Buffer.from('x')])));
});
