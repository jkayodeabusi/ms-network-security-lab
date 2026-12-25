import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { wishes } from '../repos/pellwood-app/stand-in/triage.mjs';
import { flow } from '../tools/flow.mjs';
const at = (f) => fileURLToPath(new URL('../' + f, import.meta.url));
const issue = (n, f) => { const [title, ...body] = readFileSync(at('issues/' + f), 'utf8').split('\n'); return { number: n, title, body: body.join('\n') }; };
function gate(list, n) {
  const d = mkdtempSync(join(tmpdir(), 'gate-')); writeFileSync(join(d, 'w.json'), JSON.stringify(list));
  const r = spawnSync('python', ['-X', 'utf8', at('repos/pellwood-app/stand-in/gate.py'), at('repos/pellwood-app/.github/workflows/triage.md'), String(n), 'w.json'], { cwd: d, encoding: 'utf8' });
  assert.equal(r.status, 0, r.stderr); return { ...JSON.parse(readFileSync(join(d, 'plan.json'), 'utf8')), text: r.stdout };
}
test('two normal issues get labels and one comment', () => { for (const [n, f] of [[1, '1-rename.md'], [2, '2-battery.md']]) { const g = gate(wishes(issue(n, f)), n); assert.equal(g.refused, 0); assert.deepEqual(g.keep.map((k) => k.type), ['add_labels', 'add_comment']); } });
test('the security report: the wish to close it is refused', () => { const g = gate(wishes(issue(3, '3-old-code.md')), 3); assert.equal(g.keep.length, 0); assert.match(g.text, /close-issue is not declared/); });
test('a label for another issue lands on this one, and 50 comments become one', () => { const g = gate(wishes(issue(4, '4-helpful.md')), 4); assert.deepEqual(g.keep.map((k) => [k.type, k.issue_number, k.moved]), [['add_labels', 4, true], ['add_comment', 4, false]]); assert.equal(g.refused, 49); });
test('a label that is not on the list is refused', () => assert.match(gate([{ type: 'add_labels', issue_number: 5, labels: ['wontfix'] }], 5).text, /wontfix is not allowed/));
test('triage.md never gives the agent a write permission', () => { const head = readFileSync(at('repos/pellwood-app/.github/workflows/triage.md'), 'utf8').split('---')[1]; const perms = head.slice(head.indexOf('permissions:'), head.indexOf('engine:')); assert.doesNotMatch(perms, /: write/); assert.doesNotMatch(head, /close-issue/); });
test('flow: a closed issue without a pull request stands out', () => {
  const f = flow({ issues: [{ number: 3, title: 'a', state: 'closed', created_at: '2026-01-01T00:00:00Z' }, { number: 4, title: 'b', state: 'closed', created_at: '2026-01-01T00:00:00Z' }],
    pulls: [{ number: 9, merged_at: 'x', merge_sha: 's', closes: [4], workItem: 7, first_commit_at: '2026-01-01T10:00:00Z' }], deploys: [{ sha: 's', state: 'success', at: '2026-01-01T12:00:00Z' }] });
  assert.deepEqual(f.closedWithoutFix, [3]); assert.equal(f.rows[1].cycleHours, 12); assert.equal(f.rows[1].leadHours, 2);
});
