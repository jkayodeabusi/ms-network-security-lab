// The two tests nobody wrote for two years. They judge every fix, whoever wrote it.
import test from 'node:test';
import assert from 'node:assert/strict';
import { findPermits } from '../src/permits.js';

test("O'Brien finds her permit", async () => {
  assert.deepEqual((await findPermits("O'Brien")).map((p) => p.number), ['EB-102']);
});
test('a name that is really SQL finds nothing', async () => {
  assert.deepEqual(await findPermits("x' OR '1'='1"), []);
});
