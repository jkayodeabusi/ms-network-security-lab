// T2·07 · A MODEL of the documented rules (facts O2 to O4, E2, E5, N3, N6). Not GitHub's or Entra's code.
// Two locks: GitHub's environment gate, then Entra's federated credential. A run deploys only if both say yes.
import assert from 'node:assert/strict';

const ORG = { name: 'fernmoor', id: 111 };
const app = { name: 'fernmoor-claims-assistant', id: 901, environments: { production: { branches: ['main'] } } };
const playground = { name: 'fernmoor-playground', id: 902, environments: {} };
const stranger = { name: 'fernmoor-claims-assistant', id: 777, org: { name: 'fernmoor', id: 999 }, environments: {} };

const claims = (repo, run) => {
  const org = repo.org ?? ORG;
  const base = `repo:${org.name}@${org.id}/${repo.name}@${repo.id}`;
  const tail = run.environment ? `environment:${run.environment}` : run.event === 'pull_request' ? 'pull_request' : `ref:refs/heads/${run.branch}`;
  return { sub: `${base}:${tail}`, repository_owner_id: String(org.id) };
};
const gate = (repo, run) => {
  if (!run.environment) return true;                       // no environment, no gate
  const e = repo.environments[run.environment];
  if (!e) return true;                                     // GitHub creates it, with no rules
  return run.event !== 'pull_request' && e.branches.includes(run.branch);
};
const wildcard = (p) => new RegExp('^' + p.split('*').map((x) => x.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('.*') + '$');
const entra = (creds, c) => creds.some((f) => (f.subject ? f.subject === c.sub : wildcard(f.matches).test(c.sub) && f.ownerId === c.repository_owner_id));

const exact = [{ subject: `repo:fernmoor@111/fernmoor-claims-assistant@901:environment:production` }];
const orgWide = [...exact, { matches: 'repo:fernmoor@111/*', ownerId: '111' }];
const oldFormat = [{ subject: 'repo:fernmoor/fernmoor-claims-assistant:environment:production' }];
const branchTrust = [{ subject: 'repo:fernmoor@111/fernmoor-claims-assistant@901:ref:refs/heads/main' }];

const P = 'production';
const cases = [
  ['the real deploy, from main',                         exact,       app,        { branch: 'main', environment: P }, true,  true],
  ['move 2: same repo, no environment',                  exact,       app,        { branch: 'main' },                 true,  false],
  ['move 3: environment, from branch quick-fix',         exact,       app,        { branch: 'quick-fix', environment: P }, false, true],
  ['move 4: another repo, same environment name',        exact,       playground, { branch: 'main', environment: P }, true,  false],
  ['a pull request job that names the environment',      exact,       app,        { branch: 'x', event: 'pull_request', environment: P }, false, true],
  ['a stranger who took over the old org name',          exact,       stranger,   { branch: 'main', environment: P }, true,  false],
  ['name-only subject copied from an older tutorial',    oldFormat,   app,        { branch: 'main', environment: P }, true,  false],
  ['exam trap: branch trust, then environment added',    branchTrust, app,        { branch: 'main', environment: P }, true,  false],
  ['BREAK IT: org-wide wildcard, move 4 again',          orgWide,     playground, { branch: 'main', environment: P }, true,  true],
  ['BREAK IT: org-wide wildcard, move 2 again',          orgWide,     app,        { branch: 'main' },                 true,  true],
];
let ok = 0;
console.log(`# T2·07 trust model · ${new Date().toISOString().slice(0, 16)}Z · a model of the documented rules\n`);
console.log(`${'run'.padEnd(52)}${'GitHub gate'.padEnd(13)}${'Entra'.padEnd(9)}deploys?`);
for (const [name, creds, repo, run, wantGate, wantEntra] of cases) {
  const g = gate(repo, run), e = entra(creds, claims(repo, run));
  assert.equal(g, wantGate, name); assert.equal(e, wantEntra, name); ok++;
  console.log(`${name.padEnd(52)}${(g ? 'yes' : 'NO').padEnd(13)}${(e ? 'yes' : 'NO').padEnd(9)}${g && e ? 'YES' : 'no'}`);
}
console.log(`\n${ok} of ${cases.length} as documented`);
