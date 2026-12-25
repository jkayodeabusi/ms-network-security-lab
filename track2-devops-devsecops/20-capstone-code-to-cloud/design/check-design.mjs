// T2·20 · Three designs, thirteen bad days. Then we take away one control at a time.
// MODEL: it checks our own lists. It attacks nothing, and "met" means that a control exists for it, not that it never fails.   node design/check-design.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { broken, through } from './rules.mjs';
const read = (f) => JSON.parse(readFileSync(new URL(f, import.meta.url)));
const { controls, days, designs } = read('./bad-days.json'); const { stages } = read('./reference.json'); const all = Object.keys(controls);
for (const d of days) for (const c of d.met) assert.ok(controls[c], `unknown control ${c}`);

console.log(`${days.length} bad days, ${all.length} controls\n`);
const out = {};
for (const [name, list] of Object.entries(designs)) {
  const have = new Set(list === 'all' ? all : list); const now = through(days, have);
  const worst = [...have].map((c) => { const less = new Set(have); less.delete(c); return { c, n: through(days, less).length }; }).sort((a, b) => b.n - a.n);
  const one = [...have].filter((c) => { const less = new Set(have); less.delete(c); return through(days, less).length > now.length; });
  out[name[0]] = { controls: have.size, open: now.length, worst: worst[0].n, single: one.length };
  console.log(`${name}\n  controls                              ${have.size}\n  bad days that nothing meets           ${now.length}\n  controls that stand alone             ${one.length}\n  open days if the worst one fails      ${worst[0].n}`);
  for (const d of now) console.log(`    ✗ ${d.day} (${d.from})`);
  console.log('');
}
assert.deepEqual(out.C, { controls: 19, open: 0, worst: 0, single: 0 });
assert.ok(out.A.open > out.B.open && out.B.open > 0);

console.log('The six rules, on the chosen design');
assert.deepEqual(broken(stages), []); console.log('  none broken\n');
console.log('The same rules, after three "small" changes');
const change = (id, f) => stages.map((s) => (s.id === id ? { ...s, ...f(s) } : s));
const tries = [
  ['the responder may restart by itself', change('respond', (s) => ({ agentMay: [...s.agentMay, 'restart'], person: '' })), 2],
  ['one identity for build and release, it is simpler', change('build', () => ({ identity: stages[3].identity, may: ['push an image', 'sign', 'deploy'] })), 3],
  ['the coding agent merges its own small fixes', change('code', (s) => ({ agentMay: [...s.agentMay, 'merge small fixes'] })), 1],
];
for (const [what, s, n] of tries) { const b = broken(s); assert.equal(b.length, n, `${what}: ${b}`); console.log(`  "${what}"`); for (const x of b) console.log(`    ✗ ${x}`); }
console.log('\nAll checks passed');
