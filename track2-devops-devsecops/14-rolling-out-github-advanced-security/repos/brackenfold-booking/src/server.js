import { createServer } from 'node:http';
import { parse } from 'node:url';
import { openFile } from './files.js';
import { newPassword } from './password.js';

export const app = createServer(async (req, res) => {
  const { pathname, query } = parse(req.url, true);
  try {
    if (pathname === '/file') {
      const text = await openFile(query.name);
      return res.writeHead(200, { 'content-type': 'text/plain; charset=utf-8' }).end(text);
    }
    if (pathname === '/password') {
      return res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify({ password: newPassword() }));
    }
    res.writeHead(404).end();
  } catch {
    res.writeHead(400, { 'content-type': 'text/plain' }).end('No such file.');
  }
});
