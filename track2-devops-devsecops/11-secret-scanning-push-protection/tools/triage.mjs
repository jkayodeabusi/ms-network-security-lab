// Sorts secret scanning alerts into "what to do today". Reads the alerts API's own JSON on stdin or from a file.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const PILES = {
  1: 'works, and public: rotate now',
  2: 'works: rotate today',
  3: 'waved through and closed: somebody must look again',
  4: 'unknown: ask the owner if it still works',
  5: 'dead: check the logs, then close as revoked',
};
export function pile(a) {
  if (a.state === 'resolved') return a.push_protection_bypassed && ['used_in_tests', 'false_positive'].includes(a.resolution) ? 3 : 0;
  if (a.validity === 'active') return a.publicly_leaked ? 1 : 2;
  return a.validity === 'inactive' ? 5 : 4;
}
export function triage(alerts) {
  const rows = alerts.map((a) => ({ number: a.number, type: a.secret_type, repo: a.repository?.name ?? '', created: a.created_at, pile: pile(a) })).filter((r) => r.pile);
  rows.sort((a, b) => a.pile - b.pile || a.created.localeCompare(b.created));   // oldest first inside a pile
  return { rows, count: Object.fromEntries(Object.keys(PILES).map((k) => [k, rows.filter((r) => r.pile === Number(k)).length])) };
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const t = triage(JSON.parse(readFileSync(process.argv[2] ?? 0, 'utf8').replace(/^\uFEFF/, '')));
  for (const [k, n] of Object.entries(t.count)) console.log(`${String(n).padStart(4)}  ${PILES[k]}`);
  for (const r of t.rows.filter((x) => x.pile <= 3).slice(0, 20)) console.log(`      ${r.repo}#${r.number}  ${r.type}`);
}
