// The two decisions the app makes. Pure functions, so tests/ can run them without Azure.
import { createHash } from 'node:crypto';

// Ready means: this build can do its job against the database as it is right now.
export function readiness(build, state) {
  if (build.broken) return { ok: false, why: 'this build cannot start checkout' };
  if (!state) return { ok: false, why: 'settings not loaded yet' };
  const missing = build.needs.filter((c) => !state.columns.includes(c));
  return missing.length ? { ok: false, why: `orders table has no column: ${missing.join(', ')}` } : { ok: true };
}

// A stable number from 0 to 100 for this user and this flag: the same user always gets the same answer.
// Microsoft's feature management library does this for you. The lab has no dependencies, so it is written out here.
const bucket = (text) => (createHash('sha256').update(text).digest().readUInt32LE(0) / 0xffffffff) * 100;

export function flagIsOn(flag, user, groups = []) {
  if (!flag?.enabled) return false;                                  // the kill switch
  const filter = flag.conditions?.client_filters?.find((f) => f.name === 'Microsoft.Targeting');
  if (!filter) return true;
  const a = filter.parameters.Audience;
  if (a.Exclusion?.Users?.includes(user) || a.Exclusion?.Groups?.some((g) => groups.includes(g))) return false;
  if (a.Users?.includes(user)) return true;
  if (a.Groups?.some((g) => groups.includes(g.Name) && bucket(`${user}\n${flag.id}\n${g.Name}`) < g.RolloutPercentage)) return true;
  return bucket(`${user}\n${flag.id}`) < a.DefaultRolloutPercentage;
}
