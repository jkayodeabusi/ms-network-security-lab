// T2·16 · Three strategies, one made-up month. How often is somebody stopped, and how often was it worth it?
// MODEL: it does arithmetic on strategy.json. It doesn't scan anything.   node design/check-design.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { decide, exceptionProblems } from './decide.mjs';
const read = (f) => JSON.parse(readFileSync(new URL(f, import.meta.url)));
const s = read('./strategy.json'), m = s.exampleMonth, sum = (a, f) => a.reduce((t, x) => t + f(x), 0), n = (x) => Math.round(x).toLocaleString('en-US');
const designs = {
  'A · gate on everything': () => true,
  'B · report everything': () => false,
  'C · prevent, then a small gate': (f) => decide(f, s).action === 'stop',
};
const out = {};
console.log('One month, 1,400 repos (made-up numbers)\n');
for (const [name, stops] of Object.entries(designs)) {
  const st = m.findings.filter(stops), all = sum(st, (f) => f.count), good = sum(st, (f) => f.worthStopping);
  const passed = sum(m.findings.filter((f) => !stops(f)), (f) => f.worthStopping);
  const hours = (all * m.minutesPerStop + passed * m.minutesToFixAfterRelease) / 60;
  out[name[0]] = { all, good, passed, hours, share: all ? Math.round((100 * good) / all) : null };
  console.log(`${name}\n  somebody is stopped          ${n(all)} times\n  it was worth stopping        ${n(good)} times${all ? ` (${out[name[0]].share} in 100)` : ''}\n  serious ones that go through ${n(passed)}\n  hours of work                ${n(hours)}\n`);
}
assert.deepEqual([out.A.all, out.A.good, out.A.passed], [3450, 224, 0]);
assert.deepEqual([out.B.all, out.B.passed], [0, 224]);
assert.deepEqual([out.C.all, out.C.good, out.C.passed], [290, 224, 0]);
assert.ok(out.C.hours < out.B.hours && out.B.hours < out.A.hours);

console.log('The same rules on single findings');
const base = { sure: true, isNew: true };
const cases = [
  ['a real-format key in a push', { ...base, kind: 'secret', severity: 'critical' }, 'stop at push'],
  ['the same key, in an emergency', { ...base, kind: 'secret', severity: 'critical', emergency: true }, 'stop at push'],
  ['a new SQL injection', { ...base, kind: 'code', severity: 'critical' }, 'stop at pull request'],
  ['an old one in the same file', { ...base, kind: 'code', severity: 'critical', isNew: false }, 'report, 7 days'],
  ['an old one that the internet can reach', { ...base, kind: 'code', severity: 'critical', isNew: false, reachableInProduction: true }, 'report, 2 days'],
  ['a new medium in a test file', { ...base, kind: 'code', severity: 'medium' }, 'report, 90 days'],
  ['a new high from a scanner we do not trust yet', { ...base, kind: 'infrastructure', severity: 'high', sure: false }, 'report, 30 days'],
  ['a new high in an emergency fix', { ...base, kind: 'code', severity: 'high', emergency: true }, 'report, 24 hours'],
  ['a new bad package in an emergency fix', { ...base, kind: 'dependency', severity: 'high', emergency: true }, 'stop at pull request'],
];
for (const [label, f, want] of cases) {
  const d = decide(f, s), got = d.action === 'stop' ? `stop at ${d.where}` : `report, ${d.dueHours ? `${d.dueHours} hours` : d.dueDays ? `${d.dueDays} days` : 'backlog'}`;
  assert.equal(got, want, label); console.log(`  ${label.padEnd(48)} ${got}`);
}
console.log('\nExceptions on 2026-12-24');
const res = read('./exceptions.example.json').map((e) => [e.id, exceptionProblems(e, s, '2026-12-24')]);
for (const [id, p] of res) console.log(`  ${id}  ${p.length ? '✗ ' + p.join(', ') : '✓ valid'}`);
assert.deepEqual(res.map(([, p]) => p.length), [0, 3, 2]);
console.log('\nAll checks passed');
