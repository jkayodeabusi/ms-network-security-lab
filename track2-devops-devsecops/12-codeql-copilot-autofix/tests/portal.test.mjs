// node --test tests/portal.test.mjs    no sign-in, no network, nothing to install. A real SQL database in memory.
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { cpSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const LAB = fileURLToPath(new URL('../', import.meta.url)), APP = join(LAB, 'repos/ellery-portal');
const env = { ...process.env }; delete env.NODE_TEST_CONTEXT;      // or the inner test run is skipped
const SUITE = ['--import', './test/hooks.mjs', '--test', 'test/*.test.js'];
const ATTACK = "x' OR '1'='1";

function portal(t, ...fixes) {                      // the app, plus zero or more fixes on top
  const dir = mkdtempSync(join(tmpdir(), 't212-')); t.after(() => rmSync(dir, { recursive: true, force: true }));
  cpSync(APP, dir, { recursive: true }); for (const f of fixes) cpSync(join(LAB, 'fixes', f), dir, { recursive: true });
  const run = (...a) => spawnSync(process.execPath, a, { cwd: dir, encoding: 'utf8', env });
  const ask = (path, name) => {                     // one real HTTP request
    const r = run('--import', './test/hooks.mjs', '--input-type=module', '-e', `
      import { app } from './src/server.js';
      app.listen(0, '127.0.0.1', async () => {
        const r = await fetch('http://127.0.0.1:' + app.address().port + ${JSON.stringify(path)} + '?name=' + encodeURIComponent(${JSON.stringify(name)}));
        const t = await r.text(); console.log(JSON.stringify({ status: r.status, found: r.ok ? JSON.parse(t).map((p) => p.number) : t })); app.close(); });`);
    assert.equal(r.status, 0, r.stderr); return JSON.parse(r.stdout);
  };
  return { dir, run, ask };
}

test('today: one resident is fine, one gets an error, and one visitor gets everything', (t) => {
  const p = portal(t);
  assert.deepEqual(p.ask('/permits', 'Lindqvist').found, ['EB-101']);
  assert.equal(p.ask('/permits', "O'Brien").status, 500);
  assert.deepEqual(p.ask('/permits', ATTACK).found, ['EB-101', 'EB-102', 'EB-103']);      // EB-103 is a protected address
});
test('fix 1, strip the quotes: the attack stops, and O\'Brien disappears', (t) => {
  const p = portal(t, 'strip-quotes');
  assert.deepEqual(p.ask('/permits', ATTACK).found, []); assert.deepEqual(p.ask('/permits', "O'Brien"), { status: 200, found: [] });
});
test('fix 2, the old cleaner: nothing changes for the attacker', (t) => {
  const p = portal(t, 'old-cleaner');
  assert.deepEqual(p.ask('/permits', ATTACK).found, ['EB-101', 'EB-102', 'EB-103']); assert.equal(p.ask('/permits', "O'Brien").status, 500);
});
test('fix 3, a parameter: everybody gets the right answer', (t) => {
  const p = portal(t, 'parameter');
  assert.deepEqual(p.ask('/permits', 'Lindqvist').found, ['EB-101']); assert.deepEqual(p.ask('/permits', "O'Brien").found, ['EB-102']); assert.deepEqual(p.ask('/permits', ATTACK).found, []);
});
test('the two missing tests fail fixes 1 and 2, and pass fix 3', (t) => {
  for (const [fix, fail] of [['strip-quotes', 1], ['old-cleaner', 2], ['parameter', 0]]) {
    const r = portal(t, fix, 'odd-names').run(...SUITE); assert.match(r.stdout, new RegExp(`tests 3\\b[^]*fail ${fail}\\b`), fix); assert.equal(r.status, fail ? 1 : 0);
  }
});
test('the app\'s own test is green today. That is the problem', (t) => {
  const r = portal(t).run(...SUITE); assert.match(r.stdout, /tests 1\b[^]*pass 1\b/); assert.equal(r.status, 0);
});
test('the old records library has the same hole, and the same fix', (t) => {
  assert.deepEqual(portal(t).ask('/archive', ATTACK).found, ['A-7', 'A-8']);              // A-8 is sealed
  const p = portal(t, 'clean-up'); assert.deepEqual(p.ask('/archive', ATTACK).found, []); assert.deepEqual(p.ask('/archive', 'Lindqvist').found, ['A-7']);
  assert.deepEqual(portal(t, 'clean-up', 'planning').ask('/planning', ATTACK).found, ['A-7', 'A-8']);   // the break-it brings it back
});
test('our checker: two findings today, one after the clean-up, in valid SARIF', (t) => {
  const lines = (...f) => { const s = JSON.parse(portal(t, ...f).run('checks/grants.mjs').stdout); assert.equal(s.version, '2.1.0'); assert.ok(Number(s.runs[0].tool.driver.rules[0].properties['security-severity']) >= 7);
    return s.runs[0].results.map((r) => { const l = r.locations[0].physicalLocation; return `${l.artifactLocation.uri}:${l.region.startLine}`; }); };
  assert.deepEqual(lines(), ['db/schema.sql:4', 'db/schema.sql:5']); assert.deepEqual(lines('clean-up'), ['db/schema.sql:5']);
});
test('our query is a "warning" with a high security severity: exactly what the wrong gate lets through', () => {
  const q = readFileSync(join(APP, '.github/codeql/queries/OldRecordsLookup.ql'), 'utf8');
  assert.match(q, /@problem\.severity warning/); assert.ok(Number(q.match(/@security-severity ([\d.]+)/)[1]) >= 7);
  const tools = JSON.parse(readFileSync(join(LAB, 'security/code-scanning-gate.json'), 'utf8')).rules.find((r) => r.type === 'code_scanning').parameters.code_scanning_tools;
  for (const x of tools) assert.equal(x.security_alerts_threshold, 'high_or_higher');
});
