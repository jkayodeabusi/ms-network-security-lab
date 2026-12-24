// Reads an SBOM from GitHub (SPDX JSON) and lists every package whose licence isn't on the allow list.   node tools/licences.mjs <sbom.json> <dependency-review.yml>
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

export const allowed = (yml) => yml.match(/^allow-licenses:\s*\[(.+)\]/m)[1].split(',').map((s) => s.trim());
export function outside(sbom, ok) {
  // "(MIT OR GPL-3.0)" is fine when one side is fine. "MIT AND GPL-3.0" needs both.
  const fine = (l) => l.replace(/[()]/g, '').split(' OR ').some((x) => x.split(' AND ').every((y) => ok.includes(y.trim())));
  const rows = (sbom.sbom ?? sbom).packages.filter((p) => p.externalRefs?.some((r) => /^pkg:(npm|pypi)\//.test(r.referenceLocator)));
  const licence = (p) => [p.licenseConcluded, p.licenseDeclared].find((l) => l && l !== 'NOASSERTION');
  return { total: rows.length, unknown: rows.filter((p) => !licence(p)).map((p) => p.name), notAllowed: rows.filter((p) => licence(p) && !fine(licence(p))).map((p) => ({ name: p.name, version: p.versionInfo, licence: licence(p) })) };
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const r = outside(JSON.parse(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, '')), allowed(readFileSync(process.argv[3], 'utf8')));
  if (process.argv.includes('--json')) console.log(JSON.stringify(r));
  else { console.log(`${r.total} packages, ${r.unknown.length} without a known licence, ${r.notAllowed.length} not on the list`); for (const p of r.notAllowed) console.log(`  ${p.name}@${p.version}  ${p.licence}`); }
}
