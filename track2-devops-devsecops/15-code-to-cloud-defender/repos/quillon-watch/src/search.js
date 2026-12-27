// The search box on the public site.
const { db } = require('./catalogue');

function search(words) {
  // The hole: the visitor's words become part of the question to the database
  return db.prepare(`SELECT name, year FROM titles WHERE name LIKE '%${words}%'`).all();
}
module.exports = { search };
