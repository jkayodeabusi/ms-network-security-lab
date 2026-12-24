import { Pool } from 'pg';
const pool = new Pool();

export async function findPermits(name) {
  const sql = "SELECT number, owner, street FROM permits WHERE is_public = true AND owner = '" + name + "'";
  const { rows } = await pool.query(sql);
  return rows;
}
