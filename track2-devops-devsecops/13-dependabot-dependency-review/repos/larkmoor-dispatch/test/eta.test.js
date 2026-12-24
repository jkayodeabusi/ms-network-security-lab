import test from 'node:test';
import assert from 'node:assert/strict';
import { eta } from '../src/eta.js';

test('ten stops from 08:00 is 09:10', () => assert.equal(eta(480, 10), 550));
test('a negative number of stops is refused', () => assert.throws(() => eta(480, -1), RangeError));
