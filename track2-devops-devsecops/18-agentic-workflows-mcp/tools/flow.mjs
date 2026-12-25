// From work item to production, and how long it took.   node tools/flow.mjs data.json     data = { items, pulls, deploys }
import { readFileSync } from 'node:fs';
const hours = (a, b) => Math.round((new Date(b) - new Date(a)) / 36e5 * 100) / 100;
export function flow({ issues, pulls, deploys }) {
  const rows = issues.map((i) => {
    const pr = pulls.find((p) => p.merged_at && p.closes.includes(i.number)), d = pr && deploys.filter((x) => x.sha === pr.merge_sha && x.state === 'success').sort((a, b) => a.at.localeCompare(b.at))[0];
    return { issue: i.number, title: i.title, workItem: pr?.workItem ?? null, pull: pr?.number ?? null, deployed: d?.at ?? null,
      cycleHours: d ? hours(i.created_at, d.at) : null, leadHours: d ? hours(pr.first_commit_at, d.at) : null,
      closedWithoutFix: i.state === 'closed' && !pr };
  });
  const failed = deploys.filter((d) => d.state === 'failure').length;
  return { rows, closedWithoutFix: rows.filter((r) => r.closedWithoutFix).map((r) => r.issue), deployments: deploys.length, changeFailureRate: deploys.length ? Math.round(failed / deploys.length * 100) : null };
}
if (process.argv[1]?.endsWith('flow.mjs')) {
  const f = flow(JSON.parse(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, '')));
  for (const r of f.rows) console.log(`issue ${r.issue} · ${r.title}\n   ${r.closedWithoutFix ? '⚠ closed, and no pull request fixed it' : r.pull ? `work item ${r.workItem ?? '-'} → pull request ${r.pull} → deployed ${r.deployed ?? 'not yet'}${r.cycleHours === null ? '' : ` · cycle ${r.cycleHours} h, lead ${r.leadHours} h`}` : 'open'}`);
  console.log(`closed without a fix: ${f.closedWithoutFix.join(', ') || 'none'} · deployments ${f.deployments} · change failure rate ${f.changeFailureRate ?? '-'}%`);
}
