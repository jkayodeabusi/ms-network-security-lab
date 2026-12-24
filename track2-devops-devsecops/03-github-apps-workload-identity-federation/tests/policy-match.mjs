// T2·03 · which workflow runs does the federation policy trust?   node tests/policy-match.mjs
// A model of the rule in GitHub's docs (facts F3): every condition must match exactly. It reads app/federation-policy.json,
// so you can change the policy and see who gets in. It doesn't call GitHub.
import { readFileSync } from 'node:fs';

const p = JSON.parse(readFileSync(new URL('../app/federation-policy.json', import.meta.url)));
export const trusts = (c) =>
  c.iss === p.issuer && c.repository === p.repository && c.ref === p.ref &&
  c.workflow_ref === `${p.repository}/${p.workflow_file}@${p.ref}` && p.event_name.includes(c.event_name);

const good = { iss: p.issuer, repository: p.repository, ref: 'refs/heads/main', event_name: 'workflow_dispatch',
               workflow_ref: `${p.repository}/.github/workflows/release-notes.yml@refs/heads/main` };
const cases = [
  ['the release workflow on main', {}, true],
  ['a copy of it under another file name', { workflow_ref: good.workflow_ref.replace('release-notes', 'untrusted-copy') }, false],
  ['the same file on a feature branch', { ref: 'refs/heads/try', workflow_ref: good.workflow_ref.replace('heads/main', 'heads/try') }, false],
  ['the same file in another repo', { repository: '__ORG__/larkfield-ledger', workflow_ref: good.workflow_ref.replace('release-bot', 'ledger') }, false],
  ['pull_request_target, which a stranger can trigger', { event_name: 'pull_request_target' }, false],
  ['a token from another issuer', { iss: 'https://token.example.invalid' }, false],
];
let bad = 0;
for (const [name, change, want] of cases) {
  const got = trusts({ ...good, ...change });
  if (got !== want) bad++;
  console.log(`${got === want ? 'PASS' : 'FAIL'}  ${got ? 'trusted' : 'refused'}  ${name}`);
}
console.log(`failures: ${bad} of ${cases.length}`);
process.exit(bad);
