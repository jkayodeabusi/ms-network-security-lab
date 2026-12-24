// How many of 400 made-up customers get the new checkout?   node gates/share.mjs https://host 5
// The same customer always gets the same answer, so we know the exact number to expect. "About right" would let 0 pass for 5%.
import { readFileSync } from 'node:fs';
import { flagIsOn } from '../app/lib.js';

const [host, want] = [process.argv[2], Number(process.argv[3])];
const customers = Array.from({ length: 400 }, (_, i) => `customer-${i}`);
const flag = JSON.parse(readFileSync(new URL('../flags/new-checkout.json', import.meta.url)));
flag.conditions.client_filters[0].parameters.Audience.DefaultRolloutPercentage = want;
const expected = want === 0 ? 0 : customers.filter((c) => flagIsOn(flag, c)).length;

const isNew = async (c) => (await (await fetch(`${host}/checkout?user=${c}`)).json()).checkout === 'new';
let on = 0;
const tries = Number(process.env.TRIES ?? 8);
for (let t = 1; t <= tries; t++) {                                   // the app rereads its flags every 30 seconds
  on = 0;
  for (let b = 0; b < 400; b += 20) on += (await Promise.all(customers.slice(b, b + 20).map(isNew))).filter(Boolean).length;
  if (on === expected || t === tries) break;
  await new Promise((r) => setTimeout(r, 15_000));
}
console.log(`new checkout: ${on} of 400 (asked for ${want}%, expected exactly ${expected})`);
process.exitCode = on === expected ? 0 : 1;
