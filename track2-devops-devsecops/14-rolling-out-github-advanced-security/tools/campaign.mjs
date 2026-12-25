// Which ONE class of alert do we fix together?  node tools/campaign.mjs alerts.json [--rule <id>] [--json]
import { readFileSync } from 'node:fs';
const HIGH = new Set(['high', 'critical']), LIMIT = 1000;                  // GitHub's limit for one campaign
export function classes(alerts) {
  const m = new Map();
  for (const a of alerts) if (a.state === 'open') { const c = m.get(a.rule) ?? { rule: a.rule, level: a.level, alerts: 0, repos: new Set() }; c.alerts++; c.repos.add(a.repo); m.set(a.rule, c); }
  return [...m.values()].map(c => ({ ...c, repos: c.repos.size })).sort((a, b) => b.repos - a.repos || b.alerts - a.alerts);
}
// Serious, and in many repos: one lesson, many fixes
export const choose = alerts => classes(alerts).find(c => HIGH.has(c.level));
export function build(alerts, rule, { perTeamPerWeek = 3, now = Date.now(), batch = 25 } = {}) {
  const open = alerts.filter(a => a.state === 'open' && a.rule === rule), mine = open.slice(0, LIMIT), teams = {};
  for (const a of mine) teams[a.team] = (teams[a.team] ?? 0) + 1;
  const weeks = Math.max(1, Math.ceil(Math.max(0, ...Object.values(teams)) / perTeamPerWeek));   // the slowest team sets the date
  const batches = []; for (let i = 0; i < mine.length; i += batch) batches.push(mine.slice(i, i + batch).map(a => `${a.repo}#${a.number}`));
  return { rule, alerts: mine.length, leftOut: open.length - mine.length, repos: new Set(mine.map(a => a.repo)).size, teams: Object.keys(teams).length, busiestTeam: Math.max(0, ...Object.values(teams)), weeks, due: new Date(now + weeks * 7 * 864e5).toISOString().slice(0, 10), batches };
}
if (process.argv[1]?.endsWith('campaign.mjs')) {
  const all = JSON.parse(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, '')), i = process.argv.indexOf('--rule');
  const d = process.argv.indexOf('--day'), c = build(all, i > 0 ? process.argv[i + 1] : choose(all)?.rule, d > 0 ? { now: Date.parse(process.argv[d + 1]) } : {});
  if (process.argv.includes('--json')) console.log(JSON.stringify(c));
  else {
    console.log('alerts  repos  level     class'); for (const x of classes(all)) console.log(String(x.alerts).padStart(6), String(x.repos).padStart(6), '', String(x.level ?? '-').padEnd(9), x.rule);
    console.log(`\nThe campaign: ${c.rule}. ${c.alerts} alerts, ${c.repos} repos, ${c.teams} teams. The busiest team has ${c.busiestTeam}, so: ${c.weeks} weeks, until ${c.due}. ${c.batches.length} batches to review.${c.leftOut ? ` ${c.leftOut} more than GitHub's limit of ${LIMIT}: a second campaign.` : ''}`);
  }
}
