// How is the pipeline itself?   node tools/pipeline-health.mjs runs.json     runs = what GitHub's API returns for workflow runs
import { readFileSync } from 'node:fs';
export const health = (runs) => {
  const out = {};
  for (const name of new Set(runs.map((r) => r.name))) {
    const mine = runs.filter((r) => r.name === name && r.conclusion && r.conclusion !== 'skipped'); if (!mine.length) continue;
    const mins = mine.map((r) => (new Date(r.updated_at) - new Date(r.run_started_at)) / 60000).sort((a, b) => a - b);
    const bySha = Map.groupBy(mine, (r) => `${r.head_sha} ${r.event}`);
    out[name] = { runs: mine.length, failed: mine.filter((r) => r.conclusion === 'failure').length, median_min: +mins[Math.floor(mins.length / 2)].toFixed(1), rerun_until_green: mine.filter((r) => r.run_attempt > 1 && r.conclusion === 'success').length, same_code_two_answers: [...bySha.values()].filter((g) => new Set(g.map((r) => r.conclusion)).size > 1).length };
  }
  return out;
};
export const restore = (t) => { const m = (a, b) => +((new Date(b) - new Date(a)) / 60000).toFixed(1); return { until_alert_min: m(t.released, t.alert), until_restored_min: m(t.released, t.restored) }; };
if (process.argv[2]) { const h = health(JSON.parse(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, ''))); for (const [k, v] of Object.entries(h)) console.log(`${k.padEnd(10)} runs ${v.runs} · failed ${v.failed} (${Math.round(100 * v.failed / v.runs)}%) · median ${v.median_min} min · rerun until green ${v.rerun_until_green} · same code, two answers ${v.same_code_two_answers}`); }
