// T2·10 · Two questions about each design, worked out instead of guessed: what does a thief reach, and what does a month cost?
// MODEL: it follows the arrows in boundaries.json. It doesn't test GitHub or Azure.   node design/check-design.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const d = JSON.parse(readFileSync(new URL('./boundaries.json', import.meta.url)));
const reach = (g, s) => { const seen = new Set([s]); for (const x of seen) (g[x] ?? []).forEach((y) => seen.add(y)); return Object.keys(d.targets).filter((t) => seen.has(t)); };
const out = {};
for (const [name, g] of Object.entries(d.designs)) {
  console.log(`\n${name}`); out[name] = {};
  for (const [label, s] of Object.entries(d.starts)) { const r = reach(g, s); out[name][s] = r.length; console.log(`  ${label.padEnd(36)} → ${r.length ? r.map((t) => d.targets[t]).join(', ') : g[s]?.includes('unsigned file') ? 'only its own file (which is signed and deployed later, so it still hurts)' : 'nothing in production'}`); }
}
assert.deepEqual(out['A · one box'], { pr: 4, deploy3: 3, deploy2: 3, build: 4 });
assert.deepEqual(out['C · tiers'], { pr: 0, deploy3: 1, deploy2: 1, build: 0 }); assert.deepEqual(out['B · everything locked'], out['C · tiers']);

const m = d.month, p = m.perMinute, billed = (j, s) => j * Math.ceil(s / 60), usd = (n) => `$${Math.round(n).toLocaleString('en-US')}`;   // each job is rounded up to a minute
const small = billed(m.smallChecks.jobs, m.smallChecks.seconds), builds = billed(m.builds.jobs, m.builds.seconds);
const { tier1, tier2, tier3, seconds } = m.deploys, dep = (n) => billed(n, seconds), all = tier1 + tier2 + tier3;
const cost = {
  'A · one box (hosted, standard)': (small + builds + dep(all)) * p.standard,
  'B · everything locked': (small + builds + dep(all)) * p.private4core,
  'C · tiers': small * p.slim + builds * p.standard + dep(tier3 + tier2) * p.standard + dep(tier1) * p.private4core,
};
console.log('\nA month of runner minutes, before included minutes');
for (const [k, v] of Object.entries(cost)) console.log(`  ${k.padEnd(32)} ${usd(v)}`);
console.log('\nPeople waiting for approval in a month');
console.log(`  A                                0 h (nobody asks)\n  B                                ${Math.round((all * m.approvalMinutes) / 60)} h (${all} approvals)\n  C                                ${Math.round((tier1 * m.approvalMinutes) / 60)} h (${tier1} approvals)`);
assert.ok(cost['C · tiers'] < cost['B · everything locked'] && cost['C · tiers'] < cost['A · one box (hosted, standard)']);
