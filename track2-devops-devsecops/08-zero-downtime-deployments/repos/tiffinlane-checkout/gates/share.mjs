// How many of 400 made-up customers get the new checkout?   node gates/share.mjs https://host 5
const [host, want] = [process.argv[2], Number(process.argv[3])];
let on = 0;
for (let tries = 0; tries < 6; tries++) {                            // the app rereads its flags every 30 seconds
  on = 0;
  for (let b = 0; b < 20; b++) on += (await Promise.all(Array.from({ length: 20 }, async (_, i) => (await (await fetch(`${host}/checkout?user=customer-${b * 20 + i}`)).json()).checkout === 'new'))).filter(Boolean).length;
  if (Math.abs((100 * on) / 400 - want) <= (want % 100 ? 6 : 0)) { console.log(`new checkout: ${on} of 400 (asked for ${want}%)`); process.exit(0); }
  await new Promise((r) => setTimeout(r, 15_000));
}
console.log(`new checkout: ${on} of 400, expected about ${want}%`); process.exit(1);
