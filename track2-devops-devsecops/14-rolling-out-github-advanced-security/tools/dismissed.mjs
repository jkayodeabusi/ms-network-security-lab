// Who closed what, and did they say why?  node tools/dismissed.mjs alerts.json [--json]
import { readFileSync } from 'node:fs';
export function report(alerts) {
  const d = alerts.filter(a => a.state === 'dismissed'), n = s => alerts.filter(a => a.state === s).length;
  const minute = {}; for (const a of d) { const k = `${a.dismissed_by}|${String(a.dismissed_at).slice(0, 16)}`; minute[k] = (minute[k] ?? 0) + 1; }
  const quick = Object.entries(minute).filter(([, c]) => c >= 3).map(([k, c]) => ({ by: k.split('|')[0], minute: k.split('|')[1], count: c }));
  const reasons = {}; for (const a of d) reasons[a.reason] = (reasons[a.reason] ?? 0) + 1;
  return { open: n('open'), fixed: n('fixed'), dismissed: d.length, noComment: d.filter(a => !String(a.comment ?? '').trim()).length, highNoComment: d.filter(a => !String(a.comment ?? '').trim() && ['high', 'critical'].includes(a.level)).length, reasons, quick };
}
if (process.argv[1]?.endsWith('dismissed.mjs')) {
  const r = report(JSON.parse(readFileSync(process.argv[2], 'utf8').replace(/^\uFEFF/, '')));
  if (process.argv.includes('--json')) console.log(JSON.stringify(r));
  else {
    console.log(`open ${r.open} · fixed ${r.fixed} · dismissed ${r.dismissed}`);
    console.log(`dismissed without a word: ${r.noComment}, high or critical: ${r.highNoComment}`);
    for (const [k, c] of Object.entries(r.reasons)) console.log(`  ${k}: ${c}`);
    for (const q of r.quick) console.log(`  LOOK: ${q.by} closed ${q.count} in one minute (${q.minute})`);
  }
}
