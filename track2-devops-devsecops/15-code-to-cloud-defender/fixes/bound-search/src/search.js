// The search box on the public site.
const { db } = require('./catalogue');

function search(words) {
  // The words travel next to the question, never inside it
  return db.prepare('SELECT name, year FROM titles WHERE name LIKE ?').all(`%${words}%`);
}
module.exports = { search };
