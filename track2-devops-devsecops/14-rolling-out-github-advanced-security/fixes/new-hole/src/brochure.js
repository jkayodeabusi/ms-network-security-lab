import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { join } from 'node:path';
import { parse } from 'node:url';

// "Just a small brochure page." The campaign fixed this bug everywhere last week.
export const brochures = createServer(async (req, res) => {
  const { name } = parse(req.url, true).query;
  try { res.end(await readFile(join('/srv/brochures', name), 'utf8')); } catch { res.writeHead(404).end(); }
});
