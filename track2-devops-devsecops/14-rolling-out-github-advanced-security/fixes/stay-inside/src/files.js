import { readFile } from 'node:fs/promises';
import { resolve, sep } from 'node:path';

const FOLDER = resolve(import.meta.dirname, '..', 'files');

export async function openFile(name) {
  const full = resolve(FOLDER, name);
  if (!full.startsWith(FOLDER + sep)) throw new Error('outside the folder');
  return readFile(full, 'utf8');
}
