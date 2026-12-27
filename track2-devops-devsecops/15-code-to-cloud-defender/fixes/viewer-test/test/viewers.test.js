const test = require('node:test');
const assert = require('node:assert');
const { search } = require('../src/search');
// It doesn't read the code. It behaves like a curious visitor.
for (const words of ["zzz' UNION SELECT email, plan FROM viewers --", "' OR 1=1 --", "'"]) {
  test(`never gives away viewers: ${words}`, () => assert.deepEqual(search(words), []));
}
test('an honest apostrophe finds nothing, and breaks nothing', () => assert.equal(search("Harbour's").length, 0));
