#!/usr/bin/env bash
# Scan every state of the portal with the real CodeQL tool, with the same queries as .github/workflows/codeql.yml.
#   bash tests/codeql-local.sh <path to codeql> <empty work folder>
# Needs about 23 GB of free memory at most: all eight scans run side by side.
# The tool is the free bundle from github.com/github/codeql-action/releases. Nothing is sent to GitHub.
set -u
CQ="$1"; W="$2"; here="$(cd "$(dirname "$0")/.." && pwd)"; mkdir -p "$W"
scan() { # state language fixes...
  local s="$1" l="$2"; shift 2; local d="$W/$s-$l"; rm -rf "$d"; mkdir -p "$d/src"
  cp -r "$here/repos/ellery-portal/." "$d/src/"; for f in "$@"; do cp -r "$here/fixes/$f/." "$d/src/"; done
  local q=("codeql/$l-queries:codeql-suites/$l-security-extended.qls")
  [ "$l" = javascript ] && q+=("$d/src/.github/codeql/queries")
  { "$CQ" database create "$d/db" --language="$l" --build-mode=none --source-root="$d/src" --threads=2 --ram=2800 &&
    "$CQ" database analyze "$d/db" "${q[@]}" --format=sarif-latest --output="$d/out.sarif" --threads=2 --ram=2800; } > "$d/log.txt" 2>&1 || echo "FAILED $s $l: see $d/log.txt"
}
"$CQ" query compile --warnings=error "$here/repos/ellery-portal/.github/codeql/queries/OldRecordsLookup.ql" > "$W/compile.txt" 2>&1 && echo "our query: compiles" || { echo "our query: DOES NOT COMPILE"; tail -20 "$W/compile.txt"; }
scan today javascript & scan today python & scan today actions &
scan strip-quotes javascript strip-quotes & scan old-cleaner javascript old-cleaner & scan parameter javascript parameter &
scan cleaned-up javascript parameter clean-up & scan planning javascript parameter clean-up planning & wait
node - "$W" <<'J'
const fs = require('node:fs'), path = require('node:path'), w = process.argv[2];
for (const s of ['today-javascript', 'today-python', 'today-actions', 'strip-quotes-javascript', 'old-cleaner-javascript', 'parameter-javascript', 'cleaned-up-javascript', 'planning-javascript']) {
  const f = path.join(w, s, 'out.sarif'); if (!fs.existsSync(f)) { console.log(`${s}: no result`); continue; }
  const run = JSON.parse(fs.readFileSync(f, 'utf8')).runs[0];
  const rules = [run.tool.driver, ...(run.tool.extensions ?? [])].flatMap(t => t.rules ?? []);
  console.log(`${s}: ${run.results.length} result(s)`);
  for (const r of run.results) {
    const p = rules.find(x => x.id === r.ruleId)?.properties ?? {}, at = r.locations[0].physicalLocation;
    console.log(`   ${r.ruleId} · ${p['problem.severity']} · security ${p['security-severity']} · ${at.artifactLocation.uri}:${at.region.startLine}`);
    const steps = r.codeFlows?.[0]?.threadFlows[0].locations ?? [];
    if (steps.length) console.log('      ' + steps.map(x => x.location.physicalLocation).map(x => `${path.basename(x.artifactLocation.uri)}:${x.region.startLine}`).filter((x, i, a) => x !== a[i - 1]).join(' → '));
  }
}
J
