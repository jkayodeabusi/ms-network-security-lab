// Who goes first? Sorts repos into rollout waves.  node tools/waves.mjs repos.json [--json]
import { readFileSync } from 'node:fs';
const READS = new Set(['JavaScript', 'TypeScript', 'Java', 'Kotlin', 'Python', 'C#', 'Go', 'Ruby', 'Swift', 'C', 'C++', 'Rust']);
const days = (r, now) => (now - Date.parse(r.pushed_at)) / 864e5;
export function plan(repos, { now = Date.now(), pilot = 20, wave = 200 } = {}) {
  const out = { prevent: repos.filter(r => !r.archived).length, archived: [], nothingToScan: [], askTheTeam: [], pilot: [], waves: [], sleeping: [] }, go = [];
  for (const r of repos) {
    if (r.archived) out.archived.push(r.name);
    else if (!READS.has(r.language)) out.nothingToScan.push(r.name);
    else if (r.own_scan) out.askTheTeam.push(r.name);                     // it has its own CodeQL workflow
    else if (days(r, now) > 180) out.sleeping.push(r.name);
    else go.push(r);
  }
  // Pilot: active, has tests, and never two repos of one team. We want twenty opinions, not one
  const teams = new Set();
  for (const r of [...go].sort((a, b) => days(a, now) - days(b, now))) {
    if (out.pilot.length === pilot) break;
    if (r.has_tests && !teams.has(r.team) && days(r, now) <= 90) { out.pilot.push(r.name); teams.add(r.team); }
  }
  const rest = go.filter(r => !out.pilot.includes(r.name)).sort((a, b) => (b.critical - a.critical) || days(a, now) - days(b, now));
  while (rest.length) out.waves.push(rest.splice(0, wave).map(r => r.name));
  return out;
}
if (process.argv[1]?.endsWith('waves.mjs')) {
  const p = plan(JSON.parse(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, '')), { now: process.argv.includes('--day') ? Date.parse(process.argv[process.argv.indexOf('--day') + 1]) : Date.now() });
  if (process.argv.includes('--json')) console.log(JSON.stringify(p));
  else {
    const row = (n, t) => console.log(String(n).padStart(6), '', t);
    row(p.prevent, 'prevention on day one: every repo that is not archived'); row(p.pilot.length, 'pilot: active, tested, one per team');
    p.waves.forEach((w, i) => row(w.length, `wave ${i + 1}`)); row(p.sleeping.length, 'last: nobody pushed for half a year');
    row(p.askTheTeam.length, 'ask the team: they have their own scan'); row(p.nothingToScan.length, 'no code that CodeQL reads: prevention only'); row(p.archived.length, 'archived: look for secrets only');
  }
}
