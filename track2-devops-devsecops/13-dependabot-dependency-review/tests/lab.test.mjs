// No sign-in, nothing to install, no old package is ever run:  node --test tests/lab.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { read, place, when } from '../tools/rank.mjs';
import { allowed, outside } from '../tools/licences.mjs';
import { compare, inRange, packages } from '../tools/predict.mjs';

const lab = join(import.meta.dirname, '..'), text = (f) => readFileSync(join(lab, f), 'utf8'), json = (f) => JSON.parse(text(f));
const kev = json('evidence/snapshot-kev.json'), before = read(json('evidence/snapshot-before.json'), kev), CVE = 'CVE-2021-21315';
const names = (dir) => packages(join(lab, dir)).map((p) => `${p.name}@${p.version}`);

test('versions compare the way npm and Python do', () => {
  assert.ok(compare('4.34.5', '5.3.1') < 0); assert.ok(compare('10.0.1', '9.9.9') > 0); assert.ok(compare('2.0.0-alpha', '2.0.0') < 0); assert.ok(compare('3.2a1', '3.2') < 0);
  assert.ok(inRange('4.34.5', '< 5.3.1')); assert.ok(!inRange('3.1.4', '>= 3.2a1, < 3.2.5')); assert.ok(inRange('3.1.4', '>= 3.0a1, < 3.1.13'));
});
test('the exploited package is indirect, and only "high"', () => {
  const a = before.find((x) => x.cve === CVE);
  assert.equal(a.severity, 'high'); assert.equal(a.relationship, 'transitive'); assert.equal(a.scope, 'runtime'); assert.ok(a.exploited);
});
test('by date it is near the end, by severity it is in the middle, by EPSS it is second', () => {
  assert.ok(place(before, 'newest', CVE) > before.length - 5); assert.ok(place(before, 'severity', CVE) > 100); assert.equal(place(before, 'epss', CVE), 2);
});
test('both packages on CISA\'s list land in "today", and today is a short list', () => {
  const today = before.filter((a) => when(a) === 'today');
  assert.deepEqual(before.filter((a) => a.exploited).map((a) => a.name).sort(), ['Pillow', 'systeminformation']);
  assert.ok(before.filter((a) => a.exploited).every((a) => when(a) === 'today')); assert.ok(today.length <= 12, `${today.length}`);
});
test('a development package never lands in "today"', () => assert.ok(before.filter((a) => when(a) === 'today').every((a) => a.scope !== 'development')));
test('after the update five alerts are left, all medium', () => {
  const after = read(json('evidence/snapshot-after.json'), kev);
  assert.equal(after.length, 5); assert.ok(after.every((a) => a.severity === 'medium'));
  assert.ok(!names('fixes/update').some((n) => n.startsWith('systeminformation@')));
});
test('the assistant\'s package brings a critical one in, and it is the only new package line', () => {
  const known = new Set(json('evidence/snapshot-after.json').map((a) => a.security_advisory.ghsa_id));
  const fresh = json('evidence/snapshot-agent.json').filter((a) => !known.has(a.security_advisory.ghsa_id));
  assert.deepEqual(fresh.map((a) => a.security_advisory.severity).sort(), ['critical', 'high']); assert.ok(fresh.every((a) => a.dependency.package.name === 'jsonpath-plus'));
  const old = json('fixes/update/package.json.seed').dependencies; assert.deepEqual(Object.keys(json('fixes/agent/package.json.seed').dependencies).filter((k) => !old[k]), ['jsonpath-plus']);
});
test('every licence in the updated tree is on the list, except three (GitHub reads tv4 as fine)', () => {
  const ok = allowed(text('fixes/exceptions/.github/dependency-review.yml')), lock = json('fixes/update/package-lock.json.seed').packages;
  const sbom = { packages: Object.entries(lock).filter(([k]) => k).map(([k, p]) => ({ name: k.split('node_modules/').pop(), versionInfo: p.version, licenseDeclared: typeof p.license === 'string' ? p.license : JSON.stringify(p.license), externalRefs: [{ referenceLocator: 'pkg:npm/x' }] })) };
  assert.deepEqual(outside(sbom, ok).notAllowed.map((p) => p.name).sort(), ['@pm2/js-api', 'pm2', 'tv4']);
  assert.equal(json('fixes/waybill/package-lock.json.seed').packages['node_modules/mupdf'].license, 'AGPL-3.0-or-later'); assert.ok(!ok.some((l) => /GPL/.test(l)));
});
test('"A OR B" needs one good licence, "A AND B" needs both', () => {
  const p = (l) => outside({ packages: [{ name: 'x', licenseDeclared: l, externalRefs: [{ referenceLocator: 'pkg:npm/x' }] }] }, ['MIT']).notAllowed.length;
  assert.equal(p('(MIT OR GPL-3.0)'), 0); assert.equal(p('MIT AND GPL-3.0'), 1); assert.equal(p('AGPL-3.0'), 1);
});
test('the break-it changes one line of the gate', () => {
  const a = text('fixes/exceptions/.github/dependency-review.yml').split('\n'), b = text('fixes/warn-only/.github/dependency-review.yml').split('\n');
  assert.deepEqual(b.filter((l) => !a.includes(l)).map((l) => l.split('#')[0].trim()), ['warn-only: true']); assert.equal(b.length, a.length + 1);
});
test('no file here has a name that makes GitHub raise alerts on the labs repo itself', () => {
  const all = readdirSync(lab, { recursive: true }).map((f) => f.replaceAll('\\', '/')).filter((f) => !f.startsWith('state/'));
  assert.deepEqual(all.filter((f) => /(^|\/)(package(-lock)?\.json|requirements[^/]*\.txt)$/.test(f)), []);
});
