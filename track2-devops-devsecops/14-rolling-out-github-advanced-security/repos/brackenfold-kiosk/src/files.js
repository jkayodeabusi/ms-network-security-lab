import { readFileSync } from 'node:fs';
import { join, normalize } from 'node:path';

const pages = join(import.meta.dirname, '..', 'files');

// normalize() tidies the path up. It doesn't keep anybody inside the folder.
export async function openFile(name) {
  return readFileSync(normalize(join(pages, name)), 'utf8');
}
