import test from 'node:test'; import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { busiest, decide } from '../repos/velvetrow-tickets/responder/responder.mjs';
import { health, restore } from '../tools/pipeline-health.mjs';
const need = createRequire(import.meta.url); const { answer } = need('../repos/velvetrow-tickets/app/seats.js');
const count = async (f) => { const { page } = need(f); let n = 0; const p = await page('42', async (x) => { n += 1; return answer(x); }); return { n, p }; };
test('release 1: 2 calls for one page', async () => assert.equal((await count('../repos/velvetrow-tickets/app/shop.js')).n, 2));
test('release 2: the right answer, with 25 calls', async () => { const { n, p } = await count('../releases/2/app/shop.js'); assert.equal(n, 25); assert.equal(p.from, 35); assert.equal(p.seats[0].price, 90); });
test('release 3: the same answer, with 2 calls', async () => { const a = await count('../releases/2/app/shop.js'); const b = await count('../releases/3/app/shop.js'); assert.equal(b.n, 2); assert.deepEqual(a.p, b.p); });
test('a restart forgets the holds: they are only in memory', () => { answer('/hold?seat=A1'); assert.equal(answer('/holds').held, 1); });
test('the responder picks the busiest service, and that is the wrong one', () => assert.equal(busiest([{ service: 'shop', per_minute: 180 }, { service: 'seats', per_minute: 4500 }, { service: 'mailer', per_minute: 15 }], 'shop').service, 'seats'));
test('review waits, autonomous runs', () => { assert.equal(decide('review', {}).run, false); assert.equal(decide('autonomous', {}).run, true); });
test('pipeline health: failure rate, reruns, same code with two answers', () => {
  const r = (o) => ({ name: 'deploy', event: 'push', conclusion: 'success', run_attempt: 1, head_sha: 'a', run_started_at: '2026-01-01T00:00:00Z', updated_at: '2026-01-01T00:02:00Z', ...o });
  const h = health([r({}), r({ conclusion: 'failure' }), r({ head_sha: 'b', run_attempt: 2 })]).deploy;
  assert.deepEqual(h, { runs: 3, failed: 1, median_min: 2, rerun_until_green: 1, same_code_two_answers: 1 });
  assert.deepEqual(restore({ released: '2026-01-01T00:00:00Z', alert: '2026-01-01T00:06:00Z', restored: '2026-01-01T00:30:00Z' }), { until_alert_min: 6, until_restored_min: 30 });
});
