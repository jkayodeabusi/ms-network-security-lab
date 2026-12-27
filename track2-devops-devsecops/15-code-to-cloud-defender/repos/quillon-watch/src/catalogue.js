// The catalogue and the viewers. All of it is made up, and it lives in memory only.
const Database = require('better-sqlite3');
const db = new Database(':memory:');
db.exec(`
  CREATE TABLE titles  (name TEXT, year TEXT);
  CREATE TABLE viewers (email TEXT, plan TEXT);
  INSERT INTO titles  VALUES ('The Quiet Harbour','2024'), ('Harbour Lights','2025'), ('Nine Lanterns','2026');
  INSERT INTO viewers VALUES ('ada@viewer.example','family'), ('sam@viewer.example','basic');
`);
module.exports = { db };
