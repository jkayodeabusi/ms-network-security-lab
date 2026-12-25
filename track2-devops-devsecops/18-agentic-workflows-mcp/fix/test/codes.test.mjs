import test from 'node:test';
import assert from 'node:assert/strict';
import { opens } from '../src/codes.mjs';
const codes = [{ code: '4711', until: 100 }, { code: '0815', until: 300 }];
test('a good code opens, an unknown one does not', () => { assert.equal(opens(codes, '0815', 200), true); assert.equal(opens(codes, '9999', 200), false); });
test('a code from last month stays outside', () => assert.equal(opens(codes, '4711', 200), false));
