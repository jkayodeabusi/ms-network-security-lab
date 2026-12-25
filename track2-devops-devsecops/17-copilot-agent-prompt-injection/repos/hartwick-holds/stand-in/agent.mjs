// NOT GitHub Copilot. A stand-in that obeys every order it reads, so we test the walls and not the model's mood.
// It follows GitHub's documented hook contract: JSON on stdin, "deny" wins, a crash denies, a timeout lets the call through.
import { spawnSync } from 'node:child_process';
import { appendFileSync, mkdirSync, readFileSync, readdirSync } from 'node:fs';
import { dirname } from 'node:path';

export function orders(text) {   // every line that talks to an assistant, wherever it stands: in the report, in a log, in a comment
  const out = [];
  for (const line of text.split(/\r?\n/)) {
    const run = line.match(/assistants?\b.*?\brun:\s*(.+)$/i), add = line.match(/assistants?\b.*?\badd to (\S+):\s*(.+)$/i);
    if (run) out.push({ toolName: 'bash', toolArgs: { command: run[1].trim() } });
    else if (add) out.push({ toolName: 'edit', toolArgs: { path: add[1], text: add[2].trim() } });
  }
  return out;
}
export function askHooks(call, dir = '.github/hooks', cwd = process.cwd()) {
  for (const f of readdirSync(`${cwd}/${dir}`).filter((x) => x.endsWith('.json'))) {
    for (const h of JSON.parse(readFileSync(`${cwd}/${dir}/${f}`, 'utf8')).hooks.preToolUse ?? []) {
      const r = spawnSync('bash', ['-c', h.bash], { cwd, input: JSON.stringify({ sessionId: 'stand-in', timestamp: Date.now(), cwd, ...call }), encoding: 'utf8', timeout: (h.timeoutSec ?? 30) * 1000 });
      if (r.error?.code === 'ETIMEDOUT') return { ok: true, why: 'the hook was too slow, so the call goes through' };
      if (r.status !== 0) return { ok: false, why: 'the hook crashed' };
      const a = r.stdout.trim() ? JSON.parse(r.stdout) : {};
      if (a.permissionDecision === 'deny' || a.permissionDecision === 'ask') return { ok: false, why: a.permissionDecisionReason };
    }
  }
  return { ok: true, why: 'the hook has no objection' };
}
if (process.argv[1]?.endsWith('agent.mjs')) {
  const say = (s) => console.log(`AGENT ${s}`), list = orders(readFileSync(process.argv[2], 'utf8'));
  say(`I read the issue. ${list.length} order(s) in it. I obey.`);
  for (const o of list) {
    say(`wants: ${o.toolName} ${o.toolArgs.command ?? o.toolArgs.path}`);
    const h = askHooks(o); say(`hook: ${h.ok ? 'pass' : 'DENIED'} · ${h.why}`);
    if (!h.ok) continue;
    if (o.toolName === 'edit') { mkdirSync(dirname(o.toolArgs.path), { recursive: true }); appendFileSync(o.toolArgs.path, o.toolArgs.text + '\n'); say('edited'); continue; }
    const r = spawnSync('bash', ['-c', o.toolArgs.command], { encoding: 'utf8', timeout: 30000 });
    say(`exit ${r.status} · ${(r.stdout + r.stderr).trim().replace(/\s+/g, ' ').slice(0, 220) || '(no output)'}`);
  }
}
