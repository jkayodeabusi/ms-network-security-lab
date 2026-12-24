import { Pool } from 'pg';
const pool = new Pool();

export async function findPermits(name) {
  const sql = "SELECT number, owner, street FROM permits WHERE is_public = true AND owner = $1";
  const { rows } = await pool.query(sql, [name]);
  return rows;
}
