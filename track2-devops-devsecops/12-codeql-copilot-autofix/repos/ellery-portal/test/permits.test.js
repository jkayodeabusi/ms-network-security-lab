import test from 'node:test';
import assert from 'node:assert/strict';
import { findPermits } from '../src/permits.js';

test('a resident finds their own permit', async () => {
  assert.deepEqual((await findPermits('Lindqvist')).map((p) => p.number), ['EB-101']);
});
