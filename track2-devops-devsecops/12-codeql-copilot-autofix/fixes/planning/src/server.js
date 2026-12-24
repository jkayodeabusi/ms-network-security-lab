import { createServer } from 'node:http';
import { findPermits } from './permits.js';
import { findArchived } from './archive.js';
import { findPlanning } from './planning.js';

const routes = { '/permits': findPermits, '/archive': findArchived, '/planning': findPlanning };

export const app = createServer(async (req, res) => {
  const url = new URL(req.url, 'http://portal.invalid');
  const find = routes[url.pathname];
  if (!find) { res.writeHead(404).end(); return; }
  try {
    const rows = await find(url.searchParams.get('name') ?? '');
    res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify(rows));
  } catch {
    res.writeHead(500).end('Something went wrong. Please try again later.');
  }
});
