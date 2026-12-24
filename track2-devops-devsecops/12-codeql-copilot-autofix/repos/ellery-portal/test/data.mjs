// A real SQL database, in memory. Every name is made up.
import { DatabaseSync } from 'node:sqlite';
const db = new DatabaseSync(':memory:');
db.exec(`
  CREATE TABLE permits (number TEXT, owner TEXT, street TEXT, is_public INTEGER);
  INSERT INTO permits VALUES
    ('EB-101', 'Lindqvist', '4 Harbour Lane',  1),
    ('EB-102', 'O''Brien',  '9 Mill Road',     1),
    ('EB-103', 'Sorensen',  'address withheld: protected resident', 0);
  CREATE TABLE archive (number TEXT, owner TEXT, sealed INTEGER);
  INSERT INTO archive VALUES ('A-7', 'Lindqvist', 0), ('A-8', 'Sorensen', 1);`);
export const run = (sql, values = []) => db.prepare(sql.replace(/\$(\d+)/g, '?$1')).all(...values).map((r) => ({ ...r }));
