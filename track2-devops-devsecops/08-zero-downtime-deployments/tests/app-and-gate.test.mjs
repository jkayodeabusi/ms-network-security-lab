// T2·08 · Runs the real app and the real gate on this machine. No Azure.   node --test tests/
import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { cpSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = fileURLToPath(new URL('../repos/tiffinlane-checkout/', import.meta.url));
const { flagIsOn } = await import(new URL('../repos/tiffinlane-checkout/app/lib.js', import.meta.url));
const { decide, measure } = await import(new URL('../repos/tiffinlane-checkout/gates/gate.mjs', import.meta.url));
const limits = { ...JSON.parse(readFileSync(join(repo, 'gates/gate.json'))), readyWithinSeconds: 4 };
const flag = JSON.parse(readFileSync(join(repo, 'flags/new-checkout.json')));
const at = (percent, enabled = true) => { const f = structuredClone(flag); f.enabled = enabled; f.conditions.client_filters[0].parameters.Audience.DefaultRolloutPercentage = percent; return f; };
const running = []; after(() => running.forEach((p) => p.kill()));
let port = 18080;
async function start(version, columns, f = at(0)) {
  const dir = mkdtempSync(join(tmpdir(), 't208-')); cpSync(join(repo, 'app'), dir, { recursive: true });
  writeFileSync(join(dir, 'version.json'), JSON.stringify(version));
  writeFileSync(join(dir, 'settings.json'), JSON.stringify({ 'orders-db:columns': columns, '.appconfig.featureflag/new-checkout': JSON.stringify(f) }));
  const p = spawn(process.execPath, ['server.js'], { cwd: dir, env: { ...process.env, PORT: String(++port), LOCAL_SETTINGS: join(dir, 'settings.json') } });
  running.push(p); await new Promise((r, no) => { p.stdout.once('data', r); p.once('exit', no); });
  return `http://127.0.0.1:${port}`;
}
const v1 = { version: '1', needs: ['id', 'total'], broken: false }, v2 = { version: '2', needs: ['id', 'total_cents'], broken: false };
const gate = async (host, v) => decide(limits, await measure(host, v, limits));

test('version 2 without its column: gate says stop, and says why', async () => { const g = await gate(await start(v2, 'id,total'), '2'); assert.equal(g.pass, false); assert.match(g.reasons[0], /total_cents/); });
test('after expand, version 1 and version 2 both pass', async () => { assert.equal((await gate(await start(v1, 'id,total,total_cents'), '1')).pass, true); assert.equal((await gate(await start(v2, 'id,total,total_cents'), '2')).pass, true); });
test('the wrong build in the slot does not pass', async () => { assert.match((await gate(await start(v1, 'id,total'), '2')).reasons[0], /still version 1/); });
test('a broken build answers, but not with 200', async () => { const h = await start({ ...v2, version: '3', broken: true }, 'id,total_cents'); assert.equal((await fetch(`${h}/ready`)).status, 503); assert.equal((await fetch(`${h}/checkout`)).status, 500); });
test('one failed request is enough to stop a release', () => assert.equal(decide(limits, { ready: true, requests: 60, errors: 1, p95: 10 }).pass, false));
test('slow is a failure too', () => assert.equal(decide(limits, { ready: true, requests: 60, errors: 0, p95: 9000 }).pass, false));
test('5% is about 5%, and the same customer keeps the same answer', () => {
  const users = Array.from({ length: 5000 }, (_, i) => `customer-${i}`); const five = users.filter((u) => flagIsOn(at(5), u));
  assert.ok(five.length > 200 && five.length < 300, String(five.length)); assert.ok(five.every((u) => flagIsOn(at(50), u)), 'going from 5% to 50% must not take it away from anyone');
});
test('staff see it at 0%, and the switch turns it off for them too', () => { assert.equal(flagIsOn(at(0), 'ana', ['staff']), true); assert.equal(flagIsOn(at(0), 'ana'), false); assert.equal(flagIsOn(at(100, false), 'ana', ['staff']), false); });
test('the count is exact: an app still at 0% does not pass as 5%', async () => {   // found in the live run: "within 6 points" let 0 pass
  const count = (host, want) => new Promise((r) => spawn(process.execPath, [join(repo, 'gates/share.mjs'), host, String(want)], { env: { ...process.env, TRIES: '1' } }).once('exit', r));
  const stale = await start(v2, 'id,total_cents', at(0)), fresh = await start(v2, 'id,total_cents', at(5)), off = await start(v2, 'id,total_cents', at(50, false));
  assert.equal(await count(stale, 5), 1); assert.equal(await count(fresh, 5), 0); assert.equal(await count(fresh, 50), 1); assert.equal(await count(off, 0), 0);
});
