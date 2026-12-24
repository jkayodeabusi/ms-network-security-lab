// The "key desk": a stand-in for the partner that issues payout keys. It stores fingerprints, never keys.
// Keys arrive on stdin, so they don't show up in the process list or your shell history.
//   echo KEY | node tools/desk.mjs accept|check|refuse  state/desk.json      node tools/desk.mjs new state/desk.json
import { createHash, randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const print = (k) => createHash('sha256').update(k).digest('hex');
const read = (f) => (existsSync(f) ? JSON.parse(readFileSync(f, 'utf8')) : { accepted: [] });
export function desk(action, file, key) {
  const d = read(file), p = key && print(key);
  if (action === 'new') { key = `payout-${randomBytes(24).toString('hex')}`; d.accepted.push(print(key)); writeFileSync(file, JSON.stringify(d)); return key; }
  if (!key) throw new Error('no key on stdin');
  if (action === 'check') return d.accepted.includes(p) ? '200' : '401';
  if (action === 'accept' && !d.accepted.includes(p)) d.accepted.push(p);
  if (action === 'refuse') d.accepted = d.accepted.filter((x) => x !== p);
  if (!['accept', 'refuse'].includes(action)) throw new Error(`unknown action ${action}`);
  writeFileSync(file, JSON.stringify(d)); return 'ok';
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [action, file] = process.argv.slice(2);
  // A UTF-8 console in Windows PowerShell can put a byte order mark in front of piped text
  console.log(desk(action, file, action === 'new' ? undefined : readFileSync(0, 'utf8').replace(/^\uFEFF/, '').trim()));
}
