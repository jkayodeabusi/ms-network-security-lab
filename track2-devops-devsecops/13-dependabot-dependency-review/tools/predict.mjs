// What will Dependabot say?  Reads the lock file and requirements.txt, asks GitHub's public Advisory Database (read only, through gh),
// and writes the matches in the same shape as the Dependabot alerts API. Nothing is installed.
//   node tools/predict.mjs <folder with package-lock.json.seed> <out.json> [requirements file]
// GitHub's own count can differ: it groups and filters in its own way.
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { pathToFileURL } from 'node:url';

// npm writes a pre-release as 2.0.0-alpha, Python as 3.2a1
const parts = (v) => { const [, core, pre] = v.match(/^([\d.]+)-?(.*)$/); return { n: core.split('.').map(Number), pre }; };
export function compare(a, b) {
  const x = parts(a), y = parts(b);
  for (let i = 0; i < Math.max(x.n.length, y.n.length); i++) { const d = (x.n[i] ?? 0) - (y.n[i] ?? 0); if (d) return d; }
  return x.pre && !y.pre ? -1 : !x.pre && y.pre ? 1 : 0;
}
export const inRange = (v, range) => range.split(',').every((r) => {
  const [, op, to] = r.trim().match(/^(<=|>=|<|>|=)\s*(.+)$/); const c = compare(v, to);
  return { '<': c < 0, '<=': c <= 0, '>': c > 0, '>=': c >= 0, '=': c === 0 }[op];
});
export function packages(dir, req = join(dir, 'labels/requirements.txt.seed')) {
  const lock = JSON.parse(readFileSync(join(dir, 'package-lock.json.seed'), 'utf8')), root = lock.packages[''], list = [];
  for (const [path, p] of Object.entries(lock.packages)) if (path) {
    const name = path.split('node_modules/').pop(), top = path === `node_modules/${name}`;
    list.push({ ecosystem: 'npm', name, version: p.version, scope: p.dev ? 'development' : 'runtime', relationship: top && (root.dependencies[name] || root.devDependencies[name]) ? 'direct' : 'transitive', manifest: 'package-lock.json' });
  }
  if (existsSync(req)) for (const l of readFileSync(req, 'utf8').split(/\r?\n/).filter(Boolean)) { const [name, version] = l.split('=='); list.push({ ecosystem: 'pip', name, version, scope: 'runtime', relationship: 'direct', manifest: 'labels/requirements.txt' }); }
  return list;
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [dir, out, req] = process.argv.slice(2), all = packages(dir, req), run = promisify(execFile), found = new Map(), jobs = [];
  for (const eco of ['npm', 'pip']) { const p = [...new Set(all.filter((x) => x.ecosystem === eco).map((x) => `${x.name}@${x.version}`))]; for (let i = 0; i < p.length; i += 15) jobs.push([eco, p.slice(i, i + 15)]); }
  await Promise.all([0, 1, 2, 3].map(async () => { for (let j; (j = jobs.pop());) {
    const { stdout } = await run('gh', ['api', `advisories?ecosystem=${j[0]}&type=reviewed&is_withdrawn=false&per_page=100&${j[1].map((x) => 'affects[]=' + encodeURIComponent(x)).join('&')}`], { encoding: 'utf8', maxBuffer: 1e8 });
    const r = JSON.parse(stdout); if (r.length === 100) throw new Error('more than one page of advisories: use smaller groups'); for (const a of r) found.set(a.ghsa_id, a);
  } }));
  const alerts = [];
  for (const a of found.values()) for (const v of a.vulnerabilities) {
    // one alert per advisory, version range and manifest, like GitHub's list
    const hit = all.filter((p) => p.ecosystem === v.package.ecosystem && p.name.toLowerCase() === v.package.name.toLowerCase() && inRange(p.version, v.vulnerable_version_range)); if (!hit.length) continue;
    const best = (k, first) => hit.some((h) => h[k] === first) ? first : hit[0][k];
    alerts.push({ dependency: { package: { ecosystem: v.package.ecosystem, name: v.package.name }, manifest_path: hit[0].manifest, scope: best('scope', 'runtime'), relationship: best('relationship', 'direct') },
      security_advisory: { ghsa_id: a.ghsa_id, cve_id: a.cve_id, severity: a.severity, published_at: a.published_at, summary: a.summary, epss: a.epss ? { percentage: a.epss.percentage } : null },
      security_vulnerability: { vulnerable_version_range: v.vulnerable_version_range, first_patched_version: v.first_patched_version ? { identifier: v.first_patched_version } : null } });
  }
  alerts.sort((x, y) => x.security_advisory.ghsa_id.localeCompare(y.security_advisory.ghsa_id)).forEach((x, i) => { x.number = i + 1; });
  writeFileSync(out, '[\n' + alerts.map((x) => JSON.stringify(x)).join(',\n') + '\n]\n'); console.log(`${all.length} packages, ${alerts.length} alerts`);
}
