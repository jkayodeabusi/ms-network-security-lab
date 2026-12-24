// T2·09 Step 2 · The questions a person would ask before a public package gets in. It prints facts and says no when it should.
// It can say no by itself. A yes still needs a person: approve-package.ps1 asks.   node judge-package.mjs semver 7.8.6
import { pathToFileURL } from 'node:url';
export const rules = { versionAgeDays: 14, packageAgeDays: 90 };
export function judge(doc, version, now = Date.now()) {
  if (!doc?.versions) return { ok: false, reasons: ['this package does not exist'] };
  const v = doc.versions[version]; if (!v) return { ok: false, reasons: [`version ${version} does not exist`] };
  const days = (t) => Math.floor((now - Date.parse(t)) / 864e5); const reasons = [];
  const age = days(doc.time[version]), first = days(doc.time.created);
  if (age < rules.versionAgeDays) reasons.push(`this version is ${age} days old, we wait ${rules.versionAgeDays}`);
  if (first < rules.packageAgeDays) reasons.push(`the package is ${first} days old, we wait ${rules.packageAgeDays}`);
  if (v.deprecated) reasons.push('it is deprecated');
  if (!v.repository) reasons.push('it does not say where its source is');
  const scripts = ['preinstall', 'install', 'postinstall'].filter((s) => v.scripts?.[s]);
  if (scripts.length || v.hasInstallScript) reasons.push(`it runs code when it installs (${scripts.join(', ') || 'install script'})`);
  return { ok: !reasons.length, reasons, facts: { version, age, first, maintainers: doc.maintainers?.length ?? 0, provenance: Boolean(v.dist?.attestations), integrity: v.dist?.integrity } };
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [name, version] = process.argv.slice(2);
  if (!name || !version) { console.error('usage: node judge-package.mjs <name> <exact version>'); process.exit(2); }
  const r = await fetch(`https://registry.npmjs.org/${name.replace('/', '%2F')}`);
  if (!r.ok && r.status !== 404) { console.error(`npmjs answered ${r.status}`); process.exit(2); }
  const a = judge(r.status === 404 ? null : await r.json(), version);
  console.log(JSON.stringify({ name, ...a }, null, 2)); process.exitCode = a.ok ? 0 : 1;
}
