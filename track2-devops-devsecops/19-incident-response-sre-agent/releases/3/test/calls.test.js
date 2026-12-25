// The test that was missing: not only the right answer, also how often we ask for it.
const test = require('node:test'); const assert = require('node:assert/strict');
const { page } = require('../app/shop.js'); const { answer } = require('../app/seats.js');
test('one page asks the seat service three times at most', async () => {
  let calls = 0; await page('42', async (p) => { calls += 1; return answer(p); });
  assert.ok(calls <= 3, `${calls} calls for one page`);
});
