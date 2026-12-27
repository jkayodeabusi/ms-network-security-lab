// node --test tests/lab.test.mjs     nothing to install, no sign-in
import test from 'node:test';
import assert from 'node:assert';
import fs from 'node:fs';
import Module, { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import { rank, funnel, place } from '../tools/rank.mjs';

const root = new URL('..', import.meta.url), require = createRequire(import.meta.url);
// The site uses better-sqlite3, which the container build installs. Here, Node's own SQLite plays its part: same calls, nothing to install
const load = Module._load;
Module._load = (name, ...rest) => (name === 'better-sqlite3' ? require('node:sqlite').DatabaseSync : load(name, ...rest));
const searchFrom = (file) => { const m = { exports: {} }; new Function('require', 'module', fs.readFileSync(new URL(file, root), 'utf8'))((n) => require(new URL('repos/quillon-watch/src/' + n + '.js', root).pathname.replace(/^\/(\w:)/, '$1')), m); return m.exports.search; };
const today = searchFrom('repos/quillon-watch/src/search.js'), fixed = searchFrom('fixes/bound-search/src/search.js');
const nasty = "zzz' UNION SELECT email, plan FROM viewers --";
const alerts = [
  { repo: 'quillon-recommender', number: 1, rule: 'js/command-line-injection', level: 'critical', score: 9.8, created_at: '2026-01-01' },
  { repo: 'quillon-subtitles', number: 1, rule: 'js/code-injection', level: 'critical', score: 9.3, created_at: '2026-01-01' },
  { repo: 'quillon-watch', number: 1, rule: 'js/sql-injection', level: 'high', score: 8.8, created_at: '2026-01-01' }];
const running = [{ repo: 'quillon-watch', app: 'quillon-watch', internet: true, holds: 'viewer-data' }, { repo: 'quillon-subtitles', app: 'quillon-subtitles', internet: false, holds: 'nothing' }];
const made = (what) => JSON.parse(execFileSync(process.execPath, ['tools/made-up-catalogue.mjs', what], { cwd: root, maxBuffer: 1e8 }));

test('today, the search box gives away the viewers', () => assert.ok(today(nasty).some((r) => /@viewer\.example$/.test(r.name))));
test('after the fix, it finds nothing', () => assert.equal(fixed(nasty).length, 0));
test('after the fix, a normal search still works', () => assert.equal(fixed('Lantern')[0].name, 'Nine Lanterns'));
test('by severity, the exposed one is last', () => assert.deepEqual(rank(alerts, running, ['*']).bySeverity.map((a) => a.repo), ['quillon-recommender', 'quillon-subtitles', 'quillon-watch']));
test('by place, it is first', () => assert.deepEqual(rank(alerts, running, ['*']).byPlace.map((a) => a.repo), ['quillon-watch', 'quillon-subtitles', 'quillon-recommender']));
test('two copies of an app: the exposed one counts', () => assert.equal(place('a', [{ repo: 'a', internet: false }, { repo: 'a', internet: true }], ['*']).place, 'internet'));
test('not connected is said out loud, and beats "not running"', () => {
  const r = rank(alerts, running, ['quillon-recommender', 'quillon-subtitles']);
  assert.deepEqual(r.unknown, ['quillon-watch']); assert.equal(r.byPlace[0].repo, 'quillon-subtitles'); assert.equal(r.byPlace[1].place, 'not connected');
});
test('the made-up 12,000 become one', () => assert.deepEqual(funnel(made('alerts'), made('running'), ['*']), { all: 12000, running: 2029, internet: 339, withData: 39, serious: 1 }));
test('that one was number 4,850 by severity', () => { const t = rank(made('alerts'), made('running'), ['*']).byPlace[0]; assert.equal(t.repo, 'quillon-watch'); assert.equal(t.severityRank, 4850); });
test('its place after each question: 4,850, 789, 119, 1', () => {
  const s = rank(made('alerts'), made('running'), ['*']).bySeverity, at = (keep) => s.filter(keep).findIndex((a) => a.repo === 'quillon-watch') + 1, runs = (a) => a.place === 'internet' || a.place === 'inside';
  assert.deepEqual([at(() => true), at(runs), at((a) => a.place === 'internet'), at((a) => a.place === 'internet' && a.holds)], [4850, 789, 119, 1]);
  assert.deepEqual([s.filter((a) => a.level === 'critical').length, s.filter((a) => a.level === 'critical' && !runs(a)).length], [1388, 1178]);
});
test('both images carry the address of their repo', () => { for (const r of ['watch', 'subtitles']) assert.match(fs.readFileSync(new URL(`repos/quillon-${r}/.github/workflows/ship.yml`, root), 'utf8'), /org\.opencontainers\.image\.source=\$GITHUB_SERVER_URL\/\$GITHUB_REPOSITORY/); });
