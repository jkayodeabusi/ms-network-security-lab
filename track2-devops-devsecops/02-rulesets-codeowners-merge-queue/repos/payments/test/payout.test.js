import test from 'node:test';
import assert from 'node:assert/strict';
import { canPayOut } from '../src/payout.js';

test('a payout inside the daily limit is allowed', () => assert.equal(canPayOut(5000, 10000), true));
test('a payout over the daily limit is refused', () => assert.equal(canPayOut(10001, 10000), false));
test('SECURITY: a negative payout is refused', () => assert.equal(canPayOut(-5000, 10000), false));
