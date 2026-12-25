import test, { before, after } from 'node:test';
import assert from 'node:assert/strict';
import { app } from '../src/server.js';

let base;
before(() => new Promise(ok => app.listen(0, '127.0.0.1', () => { base = `http://127.0.0.1:${app.address().port}`; ok(); })));
after(() => app.close());

test('a guest can open a file', async () => {
  const r = await fetch(`${base}/file?name=welcome.txt`);
  assert.equal(r.status, 200);
  assert.match(await r.text(), /Welcome/);
});
