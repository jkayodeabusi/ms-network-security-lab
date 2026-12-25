// 1,400 made-up repos and 3,000 made-up alerts for the offline part. Always the same, so the numbers in the video stay true.
// node tools/made-up-fleet.mjs repos | alerts
let seed = 1400; const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
const pick = list => { let x = rnd() * list.reduce((s, [, w]) => s + w, 0); for (const [v, w] of list) if ((x -= w) <= 0) return v; return list.at(-1)[0]; };
const TODAY = Date.parse('2026-12-24');
export function fleet() {
  seed = 1400;
  return Array.from({ length: 1400 }, (_, i) => ({
    name: `repo-${String(i + 1).padStart(4, '0')}`, team: `team-${1 + Math.floor(rnd() * 70)}`,
    language: pick([['JavaScript', 24], ['TypeScript', 20], ['Java', 16], ['Python', 14], ['C#', 10], ['Go', 6], ['Shell', 3], ['HCL', 3], [null, 4]]),
    pushed_at: new Date(TODAY - pick([[rnd() * 30, 45], [30 + rnd() * 150, 25], [180 + rnd() * 1500, 30]]) * 864e5).toISOString(),
    archived: rnd() < 0.12, has_tests: rnd() < 0.55, own_scan: rnd() < 0.06, critical: rnd() < 0.05,
  }));
}
export function alerts(repos = fleet()) {
  const able = repos.filter(r => ['JavaScript', 'TypeScript', 'Java', 'Python', 'C#', 'Go'].includes(r.language) && !r.archived).slice(0, 620);
  seed = 3000;
  return Array.from({ length: 3000 }, (_, i) => {
    const r = able[Math.floor(rnd() ** 1.6 * able.length)];
    const [rule, level] = pick([[['path-injection', 'high'], 11], [['log-injection', 'medium'], 22], [['reflected-xss', 'high'], 9], [['missing-rate-limiting', 'high'], 10], [['sql-injection', 'high'], 4], [['weak-cryptographic-algorithm', 'high'], 8], [['clear-text-logging', 'high'], 9], [['regex-injection', 'high'], 5], [['stack-trace-exposure', 'medium'], 14], [['hard-coded-credentials', 'critical'], 2], [['unused-variable', null], 6]]);
    return { number: i + 1, repo: r.name, team: r.team, rule, level, state: 'open', created_at: '2026-12-01T09:00:00Z' };
  });
}
if (process.argv[1]?.endsWith('made-up-fleet.mjs')) console.log(JSON.stringify(process.argv[2] === 'alerts' ? alerts() : fleet()));
