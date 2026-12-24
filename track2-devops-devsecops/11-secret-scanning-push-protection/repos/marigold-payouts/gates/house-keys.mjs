// Finds OUR OWN key format, the one GitHub has never heard of. The same patterns.json feeds the paid custom patterns.
//   node gates/house-keys.mjs --staged       before a commit (.githooks/pre-commit)
//   node gates/house-keys.mjs --range A..B    in a pull request: EVERY commit, not only the final difference
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const load = () => JSON.parse(readFileSync(new URL('./patterns.json', import.meta.url), 'utf8')).patterns;
const mask = (s) => `${s.slice(0, 10)}…(${s.length} characters)`;

export function scan(diff, patterns = load()) {
  const hits = []; let commit = 'staged', file = '', line = 0, header = true;
  for (const l of diff.split(/\r?\n/)) {
    if (l.startsWith('commit ')) { commit = l.slice(7, 14); header = true; continue; }
    if (l.startsWith('diff --git ')) { header = true; continue; }
    if (header && l.startsWith('+++ ')) { file = l.slice(4).replace(/^b\//, ''); continue; }
    const at = l.match(/^@@ -\S+ \+(\d+)/); if (at) { header = false; line = Number(at[1]); continue; }
    if (header || !l.startsWith('+')) continue;
    for (const p of patterns) {
      // GitHub's own defaults: something that isn't a letter or a digit on both sides
      for (const [, , secret] of l.slice(1).matchAll(new RegExp(`(^|[^0-9A-Za-z])(${p.pattern})(?=$|[^0-9A-Za-z])`, 'g'))) {
        if ((p.must_match ?? []).every((r) => new RegExp(r).test(secret)) && !(p.must_not_match ?? []).some((r) => new RegExp(r).test(secret)))
          hits.push({ commit, file, line, pattern: p.name, shown: mask(secret) });
      }
    }
    line++;
  }
  return hits;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [mode, range] = process.argv.slice(2);
  const args = mode === '--staged' ? ['diff', '--cached', '-U0', '--no-color', '--no-ext-diff']
    : mode === '--range' && /^[0-9a-f]{40}\.\.[0-9a-f]{40}$/.test(range ?? '') ? ['log', '-p', '-m', '-U0', '--no-color', '--no-ext-diff', '--format=commit %H', range] : null;
  if (!args) { console.error('usage: house-keys.mjs --staged | --range <sha>..<sha>'); process.exit(2); }
  const hits = scan(execFileSync('git', args, { encoding: 'utf8', maxBuffer: 256 * 1024 * 1024 }));
  for (const h of hits) console.log(`${h.commit}  ${h.file}:${h.line}  ${h.pattern}  ${h.shown}`);
  if (hits.length) { console.log('A key in a commit is already out. Change the key first, then clean up.'); console.log('T211-HOUSE-KEY-FOUND'); process.exit(1); }
  console.log('T211-NO-HOUSE-KEYS');
}
