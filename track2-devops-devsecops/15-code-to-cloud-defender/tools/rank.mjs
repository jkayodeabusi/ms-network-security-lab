// Two lists from the same alerts: by severity, and by where the code runs.
//   node tools/rank.mjs alerts.json running.json connected.json [--json] [--top 5]
// alerts.json    [{repo, number, rule, level, score, created_at}]
// running.json   [{repo, app, internet, holds}]   what Azure says is running, mapped to a repo by the label on the image
// connected.json ["*"] or a list of repos         what we are allowed to look at
import fs from 'node:fs';

const LEVEL = { critical: 4, high: 3, medium: 2, low: 1 };
const PLACE = { internet: 3, inside: 2, 'not connected': 1, 'not running': 0 };

export function place(repo, running, connected) {
  if (!connected.includes('*') && !connected.includes(repo)) return { place: 'not connected', holds: null };
  const here = running.filter((r) => r.repo === repo);
  if (!here.length) return { place: 'not running', holds: null };
  const worst = here.find((r) => r.internet) ?? here[0];
  return { place: worst.internet ? 'internet' : 'inside', holds: worst.holds && worst.holds !== 'nothing' ? worst.holds : null, app: worst.app };
}
const severity = (a, b) => LEVEL[b.level] - LEVEL[a.level] || (b.score ?? 0) - (a.score ?? 0) || a.created_at.localeCompare(b.created_at) || a.repo.localeCompare(b.repo) || a.number - b.number;

export function rank(alerts, running, connected) {
  const byRepo = new Map();
  const all = alerts.map((a) => { if (!byRepo.has(a.repo)) byRepo.set(a.repo, place(a.repo, running, connected)); return { ...a, ...byRepo.get(a.repo) }; });
  const bySeverity = [...all].sort(severity);
  bySeverity.forEach((a, i) => { a.severityRank = i + 1; });
  const byPlace = [...bySeverity].sort((a, b) => PLACE[b.place] - PLACE[a.place] || Boolean(b.holds) - Boolean(a.holds) || severity(a, b));
  byPlace.forEach((a, i) => { a.placeRank = i + 1; });
  return { bySeverity, byPlace, unknown: [...new Set(all.filter((a) => a.place === 'not connected').map((a) => a.repo))] };
}

export function funnel(alerts, running, connected) {
  const { byPlace } = rank(alerts, running, connected);
  const runs = byPlace.filter((a) => a.place === 'internet' || a.place === 'inside');
  const net = runs.filter((a) => a.place === 'internet');
  const data = net.filter((a) => a.holds);
  return { all: byPlace.length, running: runs.length, internet: net.length, withData: data.length, serious: data.filter((a) => LEVEL[a.level] >= 3).length };
}

if (process.argv[1] && import.meta.filename === fs.realpathSync(process.argv[1])) {
  const [a, r, c] = process.argv.slice(2, 5).map((f) => JSON.parse(fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, '')));
  const top = Number(process.argv[process.argv.indexOf('--top') + 1]) || 5;
  const out = rank(a, r, c);
  if (process.argv.includes('--json')) { console.log(JSON.stringify(out.byPlace)); process.exit(0); }
  const f = funnel(a, r, c), n = (x) => x.toLocaleString('en-US');
  console.log(`${n(f.all)} open alerts > ${n(f.running)} in code that runs > ${n(f.internet)} on the internet > ${n(f.withData)} next to viewer data > ${n(f.serious)} high or critical`);
  const line = (x, i) => `  ${String(i + 1).padStart(2)}. ${x.repo.padEnd(20)} ${x.level.padEnd(8)} ${x.rule.padEnd(26)} ${x.place}${x.holds ? ', ' + x.holds : ''}`;
  console.log('By severity:'); out.bySeverity.slice(0, top).forEach((x, i) => console.log(line(x, i)));
  console.log('By where it runs:'); out.byPlace.slice(0, top).forEach((x, i) => console.log(`${line(x, i)}   (was number ${n(x.severityRank)})`));
  if (out.unknown.length) console.log(`NOT CONNECTED: ${out.unknown.join(', ')}. We don't know where this code runs. That isn't the same as "it doesn't run".`);
}
