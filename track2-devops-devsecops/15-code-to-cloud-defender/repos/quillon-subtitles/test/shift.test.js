const test = require('node:test');
const assert = require('node:assert');
const server = require('../src/server');
test('adds up', async () => {
  await new Promise((ok) => server.listen(0, ok));
  const r = await fetch(`http://127.0.0.1:${server.address().port}/shift?by=2%2B0.5`);
  assert.equal((await r.json()).seconds, 2.5);
  server.close(); server.closeAllConnections();
});
