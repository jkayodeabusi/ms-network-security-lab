import { createServer } from 'node:http';
import { parse } from 'node:url';
import { openFile } from './files.js';

export const app = createServer(async (req, res) => {
  const { pathname, query } = parse(req.url, true);
  try {
    if (pathname === '/file') {
      const text = await openFile(query.name);
      return res.writeHead(200, { 'content-type': 'text/plain; charset=utf-8' }).end(text);
    }
    if (pathname === '/hello') {
      res.setHeader('content-type', 'text/html; charset=utf-8');
      return res.end('<h1>Hello ' + query.guest + '</h1>');
    }
    res.writeHead(404).end();
  } catch {
    res.writeHead(400, { 'content-type': 'text/plain' }).end('No such file.');
  }
});
