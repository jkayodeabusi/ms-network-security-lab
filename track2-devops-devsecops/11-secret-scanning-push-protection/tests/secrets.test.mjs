// node --test tests/secrets.test.mjs    no sign-in, no network. Real git in temporary folders.
import test from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { scan } from '../repos/marigold-payouts/gates/house-keys.mjs';
import { desk } from '../tools/desk.mjs';
import { pile, triage } from '../tools/triage.mjs';
import { madeUp } from '../tools/made-up-alerts.mjs';

const SRC = fileURLToPath(new URL('../repos/marigold-payouts/', import.meta.url));
// Put together here, so no key-shaped string sits in this repo
const HOUSE = ['mgld', 'live', '7h3k9q2m5x8c1v4b6n0p2r4t'].join('_');
const added = (s) => `diff --git a/a.js b/a.js\n--- a/a.js\n+++ b/a.js\n@@ -0,0 +1 @@\n+${s}\n`;

function clone(t) {
  const dir = mkdtempSync(join(tmpdir(), 't211-')); t.after(() => rmSync(dir, { recursive: true, force: true }));
  cpSync(SRC, dir, { recursive: true });
  const git = (...a) => execFileSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@example.invalid', '-c', 'core.autocrlf=false', ...a], { cwd: dir, encoding: 'utf8', stdio: 'pipe' }).trim();
  git('init', '-q', '-b', 'main'); git('add', '-A'); git('commit', '-qm', 'start');
  const gate = (...a) => spawnSync(process.execPath, ['gates/house-keys.mjs', ...a], { cwd: dir, encoding: 'utf8' });
  return { dir, git, gate };
}

test('our own key format is found, and never printed in full', () => {
  const [h] = scan(added(`const k = "${HOUSE}";`));
  assert.equal(h.pattern, 'Marigold live payout key'); assert.equal(h.line, 1); assert.ok(!h.shown.includes(HOUSE.slice(10)));
});
test('placeholders, longer words and removed lines are left alone', () => {
  assert.equal(scan(added(`mgld_live_${'x'.repeat(24)}`)).length, 0);
  assert.equal(scan(added(`${HOUSE}zz`)).length, 0);
  assert.equal(scan(added('x').replace('+x', `-${HOUSE}`)).length, 0);
});
test('a password that looks like a word: no pattern can see it', () => {
  assert.equal(scan(added('db_password = "tulip-monday-41"')).length, 0);
});
test('the hook stops a staged key', (t) => {
  const { dir, git, gate } = clone(t);
  writeFileSync(join(dir, 'config.json'), `{"key":"${HOUSE}"}\n`); git('add', '-A');
  const r = gate('--staged'); assert.equal(r.status, 1); assert.match(r.stdout, /T211-HOUSE-KEY-FOUND/); assert.ok(!r.stdout.includes(HOUSE));
});
test('added in one commit, deleted in the next: the final difference is clean, the history is not', (t) => {
  const { dir, git, gate } = clone(t); const base = git('rev-parse', 'HEAD');
  writeFileSync(join(dir, 'config.json'), `{"key":"${HOUSE}"}\n`); git('add', '-A'); git('commit', '-qm', 'quick fix');
  rmSync(join(dir, 'config.json')); git('add', '-A'); git('commit', '-qm', 'remove key');
  assert.equal(git('diff', base, 'HEAD'), '');
  const r = gate('--range', `${base}..${git('rev-parse', 'HEAD')}`); assert.equal(r.status, 1); assert.match(r.stdout, /config\.json:1/);
  assert.ok(git('log', '-p', '--all').includes(HOUSE), 'anyone who clones can still read it');
});
test('a clean branch passes', (t) => {
  const { dir, git, gate } = clone(t); const base = git('rev-parse', 'HEAD');
  writeFileSync(join(dir, 'a.txt'), 'hello\n'); git('add', '-A'); git('commit', '-qm', 'hello');
  const r = gate('--range', `${base}..${git('rev-parse', 'HEAD')}`); assert.equal(r.status, 0); assert.match(r.stdout, /T211-NO-HOUSE-KEYS/);
});
test('rotate: the old key works until the desk refuses it, and the desk never stores a key', (t) => {
  const dir = mkdtempSync(join(tmpdir(), 't211-')); t.after(() => rmSync(dir, { recursive: true, force: true })); const f = join(dir, 'desk.json');
  desk('accept', f, 'old'); assert.equal(desk('check', f, 'old'), '200');
  const fresh = desk('new', f); desk('refuse', f, 'old');
  assert.equal(desk('check', f, 'old'), '401'); assert.equal(desk('check', f, fresh), '200'); assert.ok(!readFileSync(f, 'utf8').includes(fresh));
});
test('triage: a key that was waved through is not finished, even if its alert is closed', () => {
  assert.equal(pile({ state: 'resolved', resolution: 'used_in_tests', push_protection_bypassed: true }), 3);
  assert.equal(pile({ state: 'resolved', resolution: 'revoked', push_protection_bypassed: true }), 0);
  assert.equal(pile({ state: 'open', validity: 'active', publicly_leaked: true }), 1);
  assert.equal(pile({ state: 'open', validity: null }), 4);
});
test('triage: every one of 300 alerts lands in exactly one pile', () => {
  const t = triage(madeUp()); assert.equal(Object.values(t.count).reduce((a, b) => a + b), 300);
  assert.equal(t.rows[0].pile, 1);
});
