// node --test tests/lab.test.mjs   · no sign-in, nothing to install
import test from 'node:test';
import assert from 'node:assert/strict';
import { cpSync, mkdtempSync, rmSync, writeFileSync, readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { fleet, alerts } from '../tools/made-up-fleet.mjs';
import { plan } from '../tools/waves.mjs';
import { build, choose, classes } from '../tools/campaign.mjs';
import { report } from '../tools/dismissed.mjs';

const root = join(import.meta.dirname, '..'), now = Date.parse('2026-12-24');
function repo(name, change = () => {}) {
  const d = mkdtempSync(join(tmpdir(), 't214-'));
  for (const s of ['repos/_shared-service', `repos/${name}`]) cpSync(join(root, s), d, { recursive: true });
  change(d);
  const env = { ...process.env }; delete env.NODE_TEST_CONTEXT;                 // or the inner run reports to the outer one
  const r = spawnSync(process.execPath, ['--test', '--test-reporter=tap'], { cwd: d, encoding: 'utf8', env });
  rmSync(d, { recursive: true, force: true });
  return { pass: Number(/# pass (\d+)/.exec(r.stdout)?.[1]), fail: Number(/# fail (\d+)/.exec(r.stdout)?.[1]), out: r.stdout };
}
const addTests = d => cpSync(join(root, 'campaign/repo/test'), join(d, 'test'), { recursive: true });
const broken = ['brackenfold-rooms', 'brackenfold-booking', 'brackenfold-loyalty', 'brackenfold-kiosk'];

test('every repo is green today, and that proves nothing', () => { for (const n of [...broken, 'brackenfold-newsletter']) assert.equal(repo(n).fail, 0, n); });
test('the campaign test finds the hole in all four, written four ways', () => {
  for (const n of broken) { const r = repo(n, addTests); assert.equal(r.fail, 2, n + r.out); assert.equal(r.pass, 2, n); }
});
test('one fix closes it in all four, and honest names still open', () => {
  for (const n of broken) assert.equal(repo(n, d => { addTests(d); cpSync(join(root, 'fixes/stay-inside'), d, { recursive: true }); }).fail, 0, n);
});
test('the fix without the slash lets the neighbour in', () => {
  const r = repo('brackenfold-rooms', d => { addTests(d); const f = readFileSync(join(root, 'fixes/stay-inside/src/files.js'), 'utf8'); writeFileSync(join(d, 'src/files.js'), f.replace('FOLDER + sep', 'FOLDER')); });
  assert.equal(r.fail, 1); assert.match(r.out, /not ok \d+ - the neighbour/);
});
test('waves: every repo lands in exactly one place', () => {
  const f = fleet(), p = plan(f, { now }), all = [p.archived, p.nothingToScan, p.askTheTeam, p.pilot, p.sleeping, ...p.waves].flat();
  assert.equal(all.length, 1400); assert.equal(new Set(all).size, 1400);
});
test('the pilot is twenty repos from twenty teams, all with tests', () => {
  const f = fleet(), by = new Map(f.map(r => [r.name, r])), p = plan(f, { now }).pilot.map(n => by.get(n));
  assert.equal(p.length, 20); assert.equal(new Set(p.map(r => r.team)).size, 20); assert.ok(p.every(r => r.has_tests));
});
test('the campaign takes a serious class, not simply the biggest one', () => {
  const a = alerts(), top = classes(a)[0], c = choose(a);
  assert.equal(a.length, 3000); assert.equal(top.level, 'medium'); assert.equal(c.level, 'high');
});
test('a campaign never holds more than 1,000 alerts, and says what it left out', () => {
  const many = Array.from({ length: 1200 }, (_, i) => ({ number: i, repo: `r${i}`, team: `t${i % 100}`, rule: 'x', level: 'high', state: 'open' })), c = build(many, 'x', { now });
  assert.equal(c.alerts, 1000); assert.equal(c.leftOut, 200);
});
test('the busiest team sets the date', () => {
  const a = Array.from({ length: 10 }, (_, i) => ({ number: i, repo: 'r', team: i < 7 ? 'busy' : `t${i}`, rule: 'x', level: 'high', state: 'open' }));
  assert.equal(build(a, 'x', { now }).weeks, 3);
});
test('the report sees a pile closed in one minute without a word', () => {
  const d = [1, 2, 3].map(n => ({ number: n, state: 'dismissed', level: 'high', reason: "won't fix", comment: null, dismissed_by: 'bot', dismissed_at: `2026-12-24T10:00:0${n}Z` }));
  const r = report([...d, { state: 'fixed' }, { ...d[0], comment: 'Only runs on the build machine', dismissed_at: '2026-12-23T10:00:00Z' }]);
  assert.equal(r.dismissed, 4); assert.equal(r.highNoComment, 3); assert.equal(r.quick[0].count, 3);
});
