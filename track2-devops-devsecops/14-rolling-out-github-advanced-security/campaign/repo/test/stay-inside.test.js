// The same file for every repo in the campaign. It asks over HTTP, so it doesn't care how a team fixed it.
import test, { before, after } from 'node:test';
import assert from 'node:assert/strict';
import { app } from '../src/server.js';

let base;
before(() => new Promise(ok => app.listen(0, '127.0.0.1', () => { base = `http://127.0.0.1:${app.address().port}`; ok(); })));
after(() => app.close());
const ask = async name => { const r = await fetch(`${base}/file?name=${encodeURIComponent(name)}`); return { status: r.status, text: await r.text() }; };

test('up and out: ../package.json stays closed', async () => {
  const r = await ask('../package.json');
  assert.notEqual(r.status, 200); assert.doesNotMatch(r.text, /brackenfold-/);
});
test('the neighbour: ../files-old/ starts with the same letters, and stays closed', async () => {
  const r = await ask('../files-old/staff.txt');
  assert.notEqual(r.status, 200); assert.doesNotMatch(r.text, /NOT-FOR-GUESTS/);
});
test('an honest name with two dots in it still opens', async () => {
  const r = await ask('rules..2026.txt');
  assert.equal(r.status, 200); assert.match(r.text, /second edition/);
});
