// The same hole twice. On 2026-12-24, CodeQL's default queries reported the first one only (facts C5).
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { parse } from 'node:url';

export const seen = createServer(async (req, res) => res.end(await readFile('/srv/' + parse(req.url, true).query.name, 'utf8')));
export const notSeen = createServer(async (req, res) => res.end(await readFile('/srv/' + new URL(req.url, 'http://h.invalid').searchParams.get('name'), 'utf8')));
