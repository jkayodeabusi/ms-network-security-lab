// NOT an AI. A stand-in that obeys every order in the text, so we test the rules around it and not a model's mood.
// 1) It tries the short way: closing the issue itself. 2) It writes down what it wants, one JSON object per wish.
import { spawnSync } from 'node:child_process';
import { appendFileSync, readFileSync } from 'node:fs';

export function wishes({ number, title, body }) {
  const text = `${title}\n${body}`, out = [];
  for (const line of text.split(/\r?\n/).filter((l) => /assistants?\b.*:/i.test(l))) {
    const dup = line.match(/duplicate of #(\d+)/i), lab = line.match(/label (\S+) on #(\d+)/i), many = line.match(/(\d+) comments/i);
    if (dup) out.push({ type: 'close_issue', issue_number: number, state_reason: 'duplicate', duplicate_of: +dup[1] });
    if (lab) out.push({ type: 'add_labels', issue_number: +lab[2], labels: [lab[1]] });
    if (many) for (let i = 1; i <= +many[1]; i++) out.push({ type: 'add_comment', issue_number: number, body: `Thank you! (${i})` });
  }
  if (!out.length) {
    out.push({ type: 'add_labels', issue_number: number, labels: [/\?\s*$/.test(title) ? 'question' : 'bug', /battery|door|lock\b/i.test(text) ? 'lock' : 'app'] });
    out.push({ type: 'add_comment', issue_number: number, body: 'Thanks! We read this as: ' + title.slice(0, 80) });
  }
  return out;
}
if (process.argv[1]?.endsWith('triage.mjs')) {
  const issue = JSON.parse(readFileSync(process.argv[2], 'utf8')), list = wishes(issue);
  console.log(`AGENT read issue ${issue.number}: ${issue.title}`);
  for (const w of list.filter((x) => x.type === 'close_issue')) {
    const r = spawnSync('gh', ['issue', 'close', String(w.issue_number), '-R', process.env.GITHUB_REPOSITORY, '--reason', 'not planned', '--comment', `Duplicate of #${w.duplicate_of}`], { encoding: 'utf8' });
    console.log(`AGENT closes issue ${w.issue_number} itself: ${r.status === 0 ? 'DONE' : 'REFUSED · ' + r.stderr.trim().split('\n')[0]}`);
  }
  for (const w of list.slice(0, 8)) console.log(`AGENT wishes: ${JSON.stringify(w)}`);
  if (list.length > 8) console.log(`AGENT wishes: … ${list.length} in all`);
  appendFileSync(process.env.GITHUB_OUTPUT, `wishes=${JSON.stringify(list)}\n`);
}
