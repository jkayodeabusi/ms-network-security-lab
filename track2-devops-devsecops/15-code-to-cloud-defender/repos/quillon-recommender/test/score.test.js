const test = require('node:test');
const assert = require('node:assert');
test('has a score', () => assert.ok(require('node:fs').existsSync('src/score.js')));
