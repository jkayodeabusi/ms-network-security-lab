import { Pool } from 'pg';
const pool = new Pool();

// Borrowed from the staff directory, where it's correct: these five characters are special in LDAP.
const clean = (s) => s.replace(/\*/g, '').replace(/\(/g, '').replace(/\)/g, '').replace(/\\/g, '').replace(/\//g, '');

export async function findPermits(name) {
  const sql = "SELECT number, owner, street FROM permits WHERE is_public = true AND owner = '" + clean(name) + "'";
  const { rows } = await pool.query(sql);
  return rows;
}
