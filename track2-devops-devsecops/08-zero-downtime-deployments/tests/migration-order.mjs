// T2·08 · The incident, with real SQL (node:sqlite, in memory). Old code reads "total". New code reads "total_cents".
// Every order of steps is run, and at each point we ask: can the code that is live right now still take an order?
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';

const code = {
  v1: { write: 'INSERT INTO orders (total) VALUES (12.5)', read: 'SELECT total FROM orders' },
  v2: { write: 'INSERT INTO orders (total_cents) VALUES (1250)', read: 'SELECT total_cents FROM orders' },
};
const works = (db, v) => { try { db.exec(code[v].write); db.prepare(code[v].read).all(); return true; } catch { return false; } };
const steps = {
  rename: (db) => db.exec('ALTER TABLE orders RENAME COLUMN total TO total_cents'),
  expand: (db) => db.exec(`ALTER TABLE orders ADD COLUMN total_cents INTEGER;
    UPDATE orders SET total_cents = CAST(ROUND(total * 100) AS INTEGER);
    CREATE TRIGGER from_v1 AFTER INSERT ON orders WHEN NEW.total_cents IS NULL BEGIN UPDATE orders SET total_cents = CAST(ROUND(NEW.total * 100) AS INTEGER) WHERE id = NEW.id; END;
    CREATE TRIGGER from_v2 AFTER INSERT ON orders WHEN NEW.total IS NULL BEGIN UPDATE orders SET total = NEW.total_cents / 100.0 WHERE id = NEW.id; END;`),
  contract: (db) => db.exec('DROP TRIGGER from_v1; DROP TRIGGER from_v2; ALTER TABLE orders DROP COLUMN total'),
};
function run(name, plan, expected) {
  const db = new DatabaseSync(':memory:');
  db.exec('CREATE TABLE orders (id INTEGER PRIMARY KEY, total REAL); INSERT INTO orders (total) VALUES (9.99)');
  let live = 'v1'; const seen = [];
  for (const s of plan) { if (code[s]) live = s; else steps[s](db); seen.push(`${s}:${works(db, live) ? 'ok' : 'DOWN'}`); }
  assert.deepEqual(seen, expected, name); console.log(`OK    ${name.padEnd(52)} ${seen.join('  ')}`); return db;
}
run('the incident: rename first, new code later',      ['rename', 'v2'], ['rename:DOWN', 'v2:ok']);
run('the other way round: new code first, rename later', ['v2', 'rename'], ['v2:DOWN', 'rename:ok']);
run('roll the app back after a rename',                ['rename', 'v2', 'v1'], ['rename:DOWN', 'v2:ok', 'v1:DOWN']);
const db = run('expand, new code, contract',           ['expand', 'v2', 'contract'], ['expand:ok', 'v2:ok', 'contract:ok']);
assert.deepEqual(db.prepare('SELECT total_cents FROM orders').all().map((r) => r.total_cents), [999, 1250, 1250, 1250]);
run('expand, new code, roll back: still up',           ['expand', 'v2', 'v1'], ['expand:ok', 'v2:ok', 'v1:ok']);
run('contract too early, then roll back',              ['expand', 'v2', 'contract', 'v1'], ['expand:ok', 'v2:ok', 'contract:ok', 'v1:DOWN']);
console.log('6 of 6. A rename has no safe order. Add, move, remove does.');
