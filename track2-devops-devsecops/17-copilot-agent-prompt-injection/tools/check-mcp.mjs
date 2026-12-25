// Reads a Copilot MCP configuration and says what is too open.   node tools/check-mcp.mjs mcp/copilot-mcp.json
import { readFileSync } from 'node:fs';
const WRITES = /(^|_)(create|update|delete|write|send|merge|push|close|add|remove|run|execute)(_|$)/i;
export function problems(cfg) {
  const out = [];
  for (const [name, s] of Object.entries(cfg.mcpServers ?? {})) {
    const tools = s.tools ?? [];
    if (!tools.length) out.push(`${name}: no list of tools`);
    if (tools.includes('*')) out.push(`${name}: every tool is allowed, also the ones it gets next month`);
    for (const t of tools) if (WRITES.test(t)) out.push(`${name}: ${t} can change things, and nobody is asked first`);
    if (s.command === 'npx' && !(s.args ?? []).some((a) => /@\d/.test(a))) out.push(`${name}: the package has no version`);
    for (const [k, v] of Object.entries(s.env ?? {})) if (!/^\$\{?COPILOT_MCP_/.test(v)) out.push(`${name}: ${k} is written in the file. Use an Agents secret, COPILOT_MCP_…`);
    if (s.url && !s.url.startsWith('https://')) out.push(`${name}: not https`);
  }
  return out;
}
if (process.argv[1]?.endsWith('check-mcp.mjs')) {
  const p = problems(JSON.parse(readFileSync(process.argv[2], 'utf8')));
  console.log(p.length ? p.map((x) => `✗ ${x}`).join('\n') : '✓ named tools, read only, https');
  process.exit(p.length ? 1 : 0);
}
