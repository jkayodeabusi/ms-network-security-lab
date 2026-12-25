#!/usr/bin/env bash
# Scan every state of the five repos with the real CodeQL tool and GitHub's default query suite. Nothing is sent to GitHub.
#   bash tests/codeql-local.sh <path to codeql> <empty work folder>
# The tool is the free bundle from github.com/github/codeql-action/releases. Five scans side by side, about 10 GB of memory.
set -u
CQ="$1"; W="$2"; here="$(cd "$(dirname "$0")/.." && pwd)"; mkdir -p "$W"
scan() { # state repos-with-the-fix
  local s="$1"; shift; local d="$W/$s"; rm -rf "$d"; mkdir -p "$d/src"
  for r in rooms booking loyalty kiosk newsletter; do cp -r "$here/repos/brackenfold-$r/." "$d/src/$r"; done
  if [ "$s" = fixed ]; then for r in rooms booking loyalty kiosk; do cp "$here/fixes/stay-inside/src/files.js" "$d/src/$r/src/files.js"; done; fi
  if [ "$s" = new-hole ]; then cp "$here/fixes/new-hole/src/brochure.js" "$d/src/newsletter/src/"; cp "$here/fixes/opening-hours/src/hours.js" "$d/src/newsletter/src/"; fi
  if [ "$s" = blind-spot ]; then rm -rf "$d/src/"*; cp "$here/tests/blind-spot.js" "$d/src/"; fi
  { "$CQ" database create "$d/db" --language=javascript --build-mode=none --source-root="$d/src" --threads=2 --ram=2500 &&
    "$CQ" database analyze "$d/db" codeql/javascript-queries:codeql-suites/javascript-code-scanning.qls --format=sarif-latest --output="$d/out.sarif" --threads=2 --ram=2500; } > "$d/log.txt" 2>&1 || echo "FAILED $s: see $d/log.txt"
}
scan today & scan fixed & scan new-hole & scan blind-spot & wait
"$CQ" version --format=terse
node - "$W" <<'J'
const fs = require('node:fs'), path = require('node:path'), w = process.argv[2];
for (const s of ['today', 'fixed', 'new-hole', 'blind-spot']) {
  const f = path.join(w, s, 'out.sarif'); if (!fs.existsSync(f)) { console.log(`${s}: no result`); continue; }
  const r = JSON.parse(fs.readFileSync(f, 'utf8')).runs[0].results; console.log(`${s}: ${r.length} result(s)`);
  for (const x of r.map(x => `   ${x.ruleId} · ${x.locations[0].physicalLocation.artifactLocation.uri}`).sort()) console.log(x);
}
J
