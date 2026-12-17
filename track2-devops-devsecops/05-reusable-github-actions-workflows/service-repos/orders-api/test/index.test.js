const test = require('node:test');
const assert = require('node:assert');
const { priceWithTax } = require('../src/index.js');

test('adds tax', () => { assert.strictEqual(priceWithTax(10, 20), 12); });
test('rejects strings', () => { assert.throws(() => priceWithTax('10', 20), TypeError); });
