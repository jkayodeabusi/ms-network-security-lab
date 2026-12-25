// One finding in, one answer out: stop it here, or report it with a date.
export function decide(f, s) {
  const p = s.stop.atPush, r = s.stop.atPullRequest;
  if (p.kind.includes(f.kind) && f.sure === p.sure) return { action: 'stop', where: 'push' };
  if (r.kind.includes(f.kind) && f.isNew === r.isNew && f.sure === r.sure && r.severity.includes(f.severity)) {
    if (f.emergency && s.emergency.mayWait.includes(f.kind)) return { action: 'report', dueHours: s.emergency.scanAfterHours };
    return { action: 'stop', where: 'pull request' };
  }
  const days = (f.reachableInProduction ? s.dueDaysWhenReachableInProduction : s.dueDays)[f.severity];
  return days === null ? { action: 'report', due: 'backlog' } : { action: 'report', dueDays: days };
}

// An exception is a promise with a date. Returns the reasons it isn't valid (an empty list = valid).
export function exceptionProblems(e, s, today) {
  const out = [], days = (new Date(e.expires) - new Date(e.approvedOn)) / 864e5;
  if (!e.owner) out.push('no owner');
  if (!e.reason || e.reason.length < 15) out.push('no real reason');
  if (!e.expires || Number.isNaN(days)) out.push('no end date');
  else { if (days > s.exceptions.maxDays) out.push(`longer than ${s.exceptions.maxDays} days`); if (new Date(e.expires) < new Date(today)) out.push('expired'); }
  if (e.approvedBy === e.requestedBy) out.push('approved by the person who asked');
  if (e.approverIsAgent) out.push('approved by an AI agent');
  return out;
}
