// Asks an MCP server which tools it would give an AI. Calls none of them. Settings come from the environment: MCP_URL, MCP_HEADERS (JSON), MCP_TOKEN.
const { MCP_URL: url, MCP_HEADERS: headers = '{}' } = process.env;
let session;
async function post(body) {
  const r = await fetch(url, { method: 'POST', signal: AbortSignal.timeout(20000), body: JSON.stringify({ jsonrpc: '2.0', ...body }),
    headers: { 'content-type': 'application/json', accept: 'application/json, text/event-stream', authorization: `Bearer ${process.env.MCP_TOKEN}`, ...(session ? { 'mcp-session-id': session } : {}), ...JSON.parse(headers) } });
  session = r.headers.get('mcp-session-id') ?? session;
  const t = await r.text(); if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const d = t.trim().startsWith('{') ? t : t.split('\n').filter((l) => l.startsWith('data:')).map((l) => l.slice(5)).join('');
  return d ? JSON.parse(d).result : null;
}
const i = await post({ id: 1, method: 'initialize', params: { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'lab', version: '1.0' } } });
await post({ method: 'notifications/initialized' });
const { tools } = await post({ id: 2, method: 'tools/list' });
console.log(JSON.stringify({ server: i.serverInfo.name, tools: tools.map((t) => ({ name: t.name, readOnly: t.annotations?.readOnlyHint ?? null })) }));
