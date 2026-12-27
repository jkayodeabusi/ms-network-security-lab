const test = require('node:test');
const assert = require('node:assert');
const { search } = require('../src/search');
test('finds a title', () => assert.equal(search('Lantern')[0].name, 'Nine Lanterns'));
test('finds two', () => assert.equal(search('Harbour').length, 2));
