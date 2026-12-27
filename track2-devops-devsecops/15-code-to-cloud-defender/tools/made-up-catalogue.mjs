// 12,000 made-up alerts in 900 made-up repos. Always the same numbers. SAMPLE DATA: say so whenever you show it.
//   node tools/made-up-catalogue.mjs alerts > alerts.json;  node tools/made-up-catalogue.mjs running > running.json
let seed = 20261224;
const next = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 2 ** 32; };
const pick = (list) => { let x = next() * list.reduce((s, [, w]) => s + w, 0); for (const [v, w] of list) if ((x -= w) < 0) return v; return list.at(-1)[0]; };

const repos = Array.from({ length: 899 }, (_, i) => {
  const runs = next() < 0.17, internet = runs && next() < 0.16, data = internet && next() < 0.12;
  return { repo: `repo-${String(i + 1).padStart(3, '0')}`, runs, internet, holds: data ? 'viewer-data' : 'nothing' };
});
const RULES = { critical: ['js/command-line-injection', 'js/code-injection'], high: ['js/sql-injection', 'js/path-injection', 'js/reflected-xss'], medium: ['js/log-injection', 'js/stack-trace-exposure'], low: ['js/biased-cryptographic-random'] };
const SCORE = { critical: 9.5, high: 7.8, medium: 5.5, low: 3 };
const day = (n) => new Date(Date.UTC(2024, 0, 1) + n * 864e5).toISOString().slice(0, 10);
const alerts = Array.from({ length: 11999 }, (_, i) => {
  // Code with viewer data on the internet is looked after better, so its serious alerts are rarer. Still, one got through
  const r = repos[Math.floor(next() * repos.length)];
  const level = pick(r.holds === 'viewer-data' ? [['medium', 60], ['low', 40]] : [['critical', 12], ['high', 41], ['medium', 35], ['low', 12]]);
  return { repo: r.repo, number: i + 1, rule: RULES[level][Math.floor(next() * RULES[level].length)], level, score: SCORE[level], created_at: day(Math.floor(next() * 1070)) };
});
alerts.push({ repo: 'quillon-watch', number: 1, rule: 'js/sql-injection', level: 'high', score: SCORE.high, created_at: day(765) });
const running = [...repos.filter((r) => r.runs).map((r) => ({ repo: r.repo, app: r.repo, internet: r.internet, holds: r.holds })), { repo: 'quillon-watch', app: 'quillon-watch', internet: true, holds: 'viewer-data' }];
console.log(JSON.stringify(process.argv[2] === 'running' ? running : alerts));
