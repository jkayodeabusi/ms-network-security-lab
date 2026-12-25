import test from 'node:test';
import assert from 'node:assert/strict';
import { queue } from '../src/holds.mjs';
test('the oldest request comes first', () => {
  const holds = [{ book: 'b1', reader: 'r2', asked: 20 }, { book: 'b1', reader: 'r1', asked: 10 }, { book: 'b2', reader: 'r3', asked: 5 }];
  assert.deepEqual(queue(holds, 'b1').map((h) => h.reader), ['r1', 'r2']);
});
