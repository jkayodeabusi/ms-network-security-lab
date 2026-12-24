import { test } from 'node:test';
import assert from 'node:assert/strict';
import { describe } from './console.js';
test('converts the rate', () => assert.equal(describe('4.2.0', 6), 'firmware 4.2.0: 100.0 mcg/min'));
test('refuses firmware it does not know', () => assert.match(describe('5.0.0', 6), /not supported/));
