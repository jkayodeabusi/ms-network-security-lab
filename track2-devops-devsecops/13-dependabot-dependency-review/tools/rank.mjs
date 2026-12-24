// Puts Dependabot alerts in working order.   node tools/rank.mjs <alerts.json> <kev.json> [--json]
//   alerts.json  the answer of GET /repos/{owner}/{repo}/dependabot/alerts
//   kev.json     CISA's list of exploited vulnerabilities (known_exploited_vulnerabilities.json)
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const EPSS_TODAY = 0.10;             // our own line, not a standard: 10% chance of an attack in the next 30 days
const SEVERITY = { critical: 0, high: 1, medium: 2, low: 3 };

export function read(alerts, kev) {
  const exploited = new Set(kev.vulnerabilities.map((v) => v.cveID));
  return alerts.map((a) => ({
    number: a.number, name: a.dependency.package.name, scope: a.dependency.scope, relationship: a.dependency.relationship,
    ghsa: a.security_advisory.ghsa_id, cve: a.security_advisory.cve_id, severity: a.security_advisory.severity,
    epss: a.security_advisory.epss?.percentage ?? 0, published: a.security_advisory.published_at,
    fix: a.security_vulnerability.first_patched_version?.identifier ?? null, exploited: exploited.has(a.security_advisory.cve_id),
  }));
}
export function when(a) {
  if (a.scope !== 'development' && (a.exploited || a.epss >= EPSS_TODAY)) return 'today';
  if (a.scope !== 'development' && SEVERITY[a.severity] <= 1) return 'this week';
  return 'with the weekly update';
}
const BUCKET = { today: 0, 'this week': 1, 'with the weekly update': 2 };
export const orders = {
  newest: (a, b) => b.published.localeCompare(a.published),
  severity: (a, b) => SEVERITY[a.severity] - SEVERITY[b.severity] || b.published.localeCompare(a.published),
  epss: (a, b) => b.epss - a.epss,
  ours: (a, b) => BUCKET[when(a)] - BUCKET[when(b)] || b.exploited - a.exploited || b.epss - a.epss,
};
export const place = (list, order, cve) => [...list].sort(orders[order]).findIndex((a) => a.cve === cve) + 1;

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [alertsFile, kevFile] = process.argv.slice(2); const load = (f) => JSON.parse(readFileSync(f, 'utf8').replace(/^\uFEFF/, ''));
  const list = read(load(alertsFile), load(kevFile)), cve = 'CVE-2021-21315', count = (w) => list.filter((a) => when(a) === w).length;
  const result = { total: list.length, critical: list.filter((a) => a.severity === 'critical').length, exploited: list.filter((a) => a.exploited).map((a) => a.name),
    place: Object.fromEntries(Object.keys(orders).map((o) => [o, place(list, o, cve)])), buckets: Object.fromEntries(Object.keys(BUCKET).map((w) => [w, count(w)])),
    top: [...list].sort(orders.ours).slice(0, 8) };
  if (process.argv.includes('--json')) console.log(JSON.stringify(result));
  else {
    console.log(`${result.total} alerts, ${result.critical} critical, on CISA's list: ${result.exploited.join(', ') || 'none'}\n`);
    for (const [o, p] of Object.entries(result.place)) console.log(`  sorted by ${o.padEnd(9)} systeminformation ${cve} is number ${p}`);
    console.log(''); for (const [w, n] of Object.entries(result.buckets)) console.log(`  ${w.padEnd(23)} ${n}`);
    console.log(''); for (const a of result.top) console.log(`  ${a.name.padEnd(20)} ${a.severity.padEnd(9)} EPSS ${(a.epss * 100).toFixed(1).padStart(5)}%  ${a.exploited ? 'EXPLOITED' : '         '}  ${a.relationship.padEnd(10)} ${a.cve ?? a.ghsa}`);
  }
}
