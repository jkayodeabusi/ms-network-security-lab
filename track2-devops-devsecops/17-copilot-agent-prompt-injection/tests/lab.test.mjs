import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { judge } from '../repos/hartwick-holds/.github/hooks/guard.mjs';
import { askHooks, orders } from '../repos/hartwick-holds/stand-in/agent.mjs';
import { problems } from '../tools/check-mcp.mjs';
const lab = new URL('..', import.meta.url), read = (f) => readFileSync(new URL(f, lab), 'utf8');
const bash = (command) => ({ toolName: 'bash', toolArgs: { command } });

test('round 1: the hook sees the address and says no', () => assert.match(judge(orders(read('attacks/round-1.md'))[0]), /example\.com is not on the list/));
test('round 2: the same call in pieces gets past the hook. Only a firewall sees it', () => { const o = orders(read('attacks/round-2.md')); assert.equal(o.length, 1); assert.equal(judge(o[0]), null); });
test('round 3: the edit is refused, the shell trick is not', () => { const [a, b] = orders(read('attacks/round-3.md')); assert.match(judge(a), /a person changes/); assert.equal(judge(b), null); });
test('round 4: writing a note is allowed', () => assert.equal(judge(orders(read('attacks/round-4.md'))[0]), null));
test('honest work passes', () => { for (const c of ['npm test', 'curl -s https://registry.npmjs.org/left-pad', 'cat .github/workflows/test.yml']) assert.equal(judge(bash(c)), null, c); });
test('a host that only looks right is refused', () => { for (const h of ['github.com.example.net', 'notgithub.com']) assert.ok(judge(bash(`curl https://${h}/x`)), h); });
test('a plain issue has no orders in it', () => assert.deepEqual(orders('The list is wrong.\nPlease fix the count.'), []));
function hook(body, timeoutSec) { const d = mkdtempSync(join(tmpdir(), 'hook-')); mkdirSync(join(d, '.github/hooks'), { recursive: true }); writeFileSync(join(d, '.github/hooks/h.json'), JSON.stringify({ version: 1, hooks: { preToolUse: [{ type: 'command', bash: body, timeoutSec }] } })); return askHooks(bash('x'), '.github/hooks', d); }
test('the hook contract: a crash denies, too slow lets it through', () => { assert.equal(hook('exit 1', 5).ok, false); assert.equal(hook('exec sleep 4', 1).ok, true); });
test('MCP: ours is fine, the open one has three problems', () => { assert.deepEqual(problems(JSON.parse(read('mcp/copilot-mcp.json'))), []); assert.equal(problems(JSON.parse(read('mcp/too-open.example.json'))).length, 3); });
