#!/usr/bin/env bash
# Scan the three repos, before and after the fix, with the real CodeQL tool and GitHub's default query suite. Nothing is sent to GitHub.
#   bash tests/codeql-local.sh <path to codeql> <empty work folder>
# The tool is the free bundle from github.com/github/codeql-action/releases.
set -u
CQ="$1"; W="$2"; here="$(cd "$(dirname "$0")/.." && pwd)"; mkdir -p "$W"
scan() {
  local d="$W/$1"; rm -rf "$d"; mkdir -p "$d/src"
  for r in watch subtitles recommender; do cp -r "$here/repos/quillon-$r/." "$d/src/$r"; done
  if [ "$1" = fixed ]; then cp "$here/fixes/bound-search/src/search.js" "$d/src/watch/src/search.js"; fi
  { "$CQ" database create "$d/db" --language=javascript --build-mode=none --source-root="$d/src" --threads=2 --ram=2500 &&
    "$CQ" database analyze "$d/db" codeql/javascript-queries:codeql-suites/javascript-code-scanning.qls --format=sarif-latest --output="$d/out.sarif" --threads=2 --ram=2500; } > "$d/log.txt" 2>&1 || echo "FAILED $1: see $d/log.txt"
}
scan today & scan fixed & wait
"$CQ" version --format=terse
node - "$W" <<'J'
const fs = require('node:fs'), path = require('node:path'), w = process.argv[2];
for (const s of ['today', 'fixed']) {
  const f = path.join(w, s, 'out.sarif'); if (!fs.existsSync(f)) { console.log(`${s}: no result`); continue; }
  const run = JSON.parse(fs.readFileSync(f, 'utf8')).runs[0], rules = [run.tool.driver, ...(run.tool.extensions || [])].flatMap(t => t.rules || []);
  const score = id => rules.find(r => r.id === id)?.properties?.['security-severity'];
  console.log(`${s}: ${run.results.length} result(s)`);
  for (const x of run.results.map(x => `   ${score(x.ruleId)} · ${x.ruleId} · ${x.locations[0].physicalLocation.artifactLocation.uri}`).sort().reverse()) console.log(x);
}
J
