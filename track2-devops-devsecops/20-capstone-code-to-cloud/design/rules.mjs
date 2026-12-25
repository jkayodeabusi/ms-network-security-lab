// Six rules for a code-to-cloud pipeline with AI agents in it. Give it your own reference.json: an empty list means no rule is broken.
const writes = /deploy|swap|restart|merge|approve|delete|sign|push an image/i;
export function broken(stages) {
  const out = [];
  const ids = stages.map((s) => s.identity.trim().toLowerCase());
  for (const s of stages) {
    if (!s.identity) out.push(`${s.id}: no identity of its own`);
    if (ids.filter((i) => i === s.identity.trim().toLowerCase()).length > 1) out.push(`${s.id}: shares its identity with another stage`);
    for (const a of s.agentMay) if (writes.test(a)) out.push(`${s.id}: an agent may "${a}"`);
    if (s.blast === 'high' && !s.person) out.push(`${s.id}: big blast radius, and no person`);
    if (!s.handsOn) out.push(`${s.id}: hands nothing on, so the next stage has to believe it`);
    if (s.may.some((m) => /push an image|sign/i.test(m)) && s.may.some((m) => /deploy/i.test(m))) out.push(`${s.id}: the same identity builds and deploys`);
  }
  return out;
}
// Which bad days are met by nothing that is left?
export const through = (days, have) => days.filter((d) => !d.met.some((c) => have.has(c)));
