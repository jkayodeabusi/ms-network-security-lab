import { readFile } from 'node:fs/promises';
import { join } from 'node:path';

const FOLDER = join(import.meta.dirname, '..', 'files');

// Room guides are plain text files, one per room type.
export function openFile(name) {
  return readFile(join(FOLDER, name), 'utf8');
}
