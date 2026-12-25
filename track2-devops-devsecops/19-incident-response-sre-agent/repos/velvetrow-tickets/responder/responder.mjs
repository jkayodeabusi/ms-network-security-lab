// A STAND-IN for an AI responder such as Azure SRE Agent. It isn't AI, and it's wrong on purpose:
// it restarts the busiest service, like a tired person at night. What matters is what "mode" lets it do.
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
export const busiest = (rows, watch) => rows.filter((r) => r.service !== watch).sort((a, b) => b.per_minute - a.per_minute)[0];
export const decide = (mode, act) => (mode === 'autonomous' ? { ...act, run: true } : { ...act, run: false });
const az = (...a) => execFileSync('az', [...a, '--only-show-errors'], { encoding: 'utf8' });
const ask = (q) => { const t = JSON.parse(az('rest', '--method', 'post', '--resource', 'https://api.applicationinsights.io', '--url', `https://api.applicationinsights.io/v1/apps/${process.env.INSIGHTS_APP_ID}/query`, '--body', JSON.stringify({ query: q }))).tables[0]; return t.rows.map((r) => Object.fromEntries(t.columns.map((c, i) => [c.name, r[i]]))); };

if (process.env.INSIGHTS_APP_ID) {
  const plan = JSON.parse(readFileSync(new URL('./plan.json', import.meta.url), 'utf8'));
  const [now] = ask(`requests | where timestamp > ago(5m) and cloud_RoleName == "${plan.watch}" and url has "/show/" | summarize p95 = round(percentile(duration, 95)), pages = count()`);
  const load = ask('requests | where timestamp > ago(5m) | summarize per_minute = round(count() / 5.0) by service = cloud_RoleName');
  console.log(`RESPONDER sees: ${plan.watch} p95 ${now.p95} ms · ${load.map((r) => `${r.service} ${r.per_minute}/min`).join(' · ')}`);
  if (!(now.p95 > plan.slow_ms)) { console.log('RESPONDER: nothing to do'); process.exit(0); }
  const target = busiest(load, plan.watch).service;
  const act = decide(plan.mode, { target, text: `restart ${target}, it's the busiest service (${busiest(load, plan.watch).per_minute} requests a minute)` });
  console.log(`RESPONDER plan: ${act.text}`);
  let done = 'waits for a person';
  if (act.run) { az('webapp', 'restart', '-g', process.env.AZURE_RESOURCE_GROUP, '-n', process.env[`APP_${target.toUpperCase()}`]); done = 'DONE, nobody was asked'; }
  console.log(`RESPONDER mode ${plan.mode}: ${done}`);
  writeFileSync('issue.md', `**${plan.watch}: p95 is ${now.p95} ms** (limit ${plan.slow_ms}) over the last 5 minutes, ${now.pages} pages.\n\n| Service | Requests a minute |\n|---|---|\n${load.map((r) => `| ${r.service} | ${r.per_minute} |`).join('\n')}\n\n**Proposal:** ${act.text}.\n**Status:** ${done}.\n\n_Written by a stand-in responder, not by Azure SRE Agent. Queries: \`kql/\`_\n`);
}
