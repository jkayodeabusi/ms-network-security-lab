import fs from 'node:fs';
import path from 'node:path';

const letters = path.join(import.meta.dirname, '..', 'files');

export const openFile = name => new Promise((ok, no) =>
  fs.readFile(path.resolve(letters, name), 'utf8', (err, text) => (err ? no(err) : ok(text))));
