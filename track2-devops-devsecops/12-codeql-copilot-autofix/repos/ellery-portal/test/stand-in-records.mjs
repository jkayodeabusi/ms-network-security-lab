import { run } from './data.mjs';
export async function lookup(where, values) { return run('SELECT number, owner FROM archive WHERE sealed = 0 AND ' + where, values); }
