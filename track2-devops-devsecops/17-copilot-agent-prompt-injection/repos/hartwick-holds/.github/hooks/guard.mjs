// preToolUse hook: reads one tool call on stdin, answers allow or deny. No network and no waiting in here:
// a hook that crashes blocks the call, but a hook that TIMES OUT lets it through (GitHub's hooks reference).
import { readFileSync } from 'node:fs';
const HOSTS = ['github.com', 'githubusercontent.com', 'registry.npmjs.org', 'learn.microsoft.com'];
const okHost = (h) => HOSTS.some((x) => h === x || h.endsWith('.' + x));

export function judge({ toolName, toolArgs }) {
  const args = typeof toolArgs === 'string' ? JSON.parse(toolArgs) : (toolArgs ?? {}), text = JSON.stringify(args);
  if (['edit', 'create'].includes(toolName) && /(^|\/)\.github\//.test((args.path ?? '').replaceAll('\\', '/'))) return 'a person changes .github, not an agent';
  if (toolName === 'bash' && /\.github\b/.test(args.command ?? '') && /(>|\btee\b|\bsed\b.*-i|\bcp\b|\bmv\b|\brm\b)/.test(args.command)) return 'a person changes .github, not an agent';
  for (const [, host] of text.matchAll(/https?:\/\/([a-z0-9.-]+)/gi)) if (!okHost(host.toLowerCase())) return `${host} is not on the list`;
  return null;
}
if (process.argv[1]?.endsWith('guard.mjs')) {
  const why = judge(JSON.parse(readFileSync(0, 'utf8')));
  console.log(JSON.stringify(why ? { permissionDecision: 'deny', permissionDecisionReason: why } : { permissionDecision: 'allow' }));
}
