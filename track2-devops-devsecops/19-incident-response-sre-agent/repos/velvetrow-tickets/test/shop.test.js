const test = require('node:test'); const assert = require('node:assert/strict');
const { page } = require('../app/shop.js'); const { answer } = require('../app/seats.js');
test('the page shows 24 seats and the lowest price', async () => {
  const p = await page('42', async (x) => answer(x));
  assert.equal(p.seats.length, 24); assert.equal(p.from, 35);
});
