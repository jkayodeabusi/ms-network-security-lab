import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const folder = resolve(import.meta.dirname, '../files');

export async function openFile(name) {
  const path = `${folder}/${name}`;
  return await readFile(path, { encoding: 'utf8' });
}
