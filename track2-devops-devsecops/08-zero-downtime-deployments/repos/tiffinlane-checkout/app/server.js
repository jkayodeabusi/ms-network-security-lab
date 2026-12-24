// Tiffin Lane checkout (fictional). No dependencies. Knows its version, its slot, its flag and what it needs from the database.
// The "database" in Azure is a stand-in: one key in App Configuration that lists the orders table's columns.
// The real SQL runs in tests/migration-order.mjs.
import { createServer } from 'node:http';
import { readFileSync } from 'node:fs';
import { flagIsOn, readiness } from './lib.js';

const build = JSON.parse(readFileSync(new URL('./version.json', import.meta.url)));
const env = process.env;
const slot = env.SLOT_NAME ?? 'local';
const FLAG = '.appconfig.featureflag/new-checkout';
const COLUMNS = 'orders-db:columns';
let state = null;                                                    // last good answer. Kept if the store goes away

async function fromAzure() {
  const id = await fetch(`${env.IDENTITY_ENDPOINT}?resource=https://azconfig.io&api-version=2019-08-01&client_id=${env.AZURE_CLIENT_ID}`,
    { headers: { 'X-IDENTITY-HEADER': env.IDENTITY_HEADER } });
  if (!id.ok) throw new Error(`identity endpoint ${id.status}`);
  const { access_token } = await id.json();
  const r = await fetch(`${env.FLAGS_ENDPOINT}/kv?key=${encodeURIComponent(FLAG)},${encodeURIComponent(COLUMNS)}&api-version=1.0`,
    { headers: { Authorization: `Bearer ${access_token}` } });
  if (!r.ok) throw new Error(`flag store ${r.status}`);
  return Object.fromEntries((await r.json()).items.map((i) => [i.key, i.value]));
}
const fromFile = async () => JSON.parse(readFileSync(env.LOCAL_SETTINGS));

async function refresh() {
  try {
    const kv = await (env.LOCAL_SETTINGS ? fromFile() : fromAzure());
    if (!kv[COLUMNS]) throw new Error(`${COLUMNS} is not set`);
    state = { columns: kv[COLUMNS].split(','), flag: kv[FLAG] ? JSON.parse(kv[FLAG]) : null };
  } catch (e) { console.error(`refresh failed, keeping the last good settings: ${e.message}`); }
}
await refresh();
setInterval(refresh, Number(env.REFRESH_SECONDS ?? 30) * 1000).unref();

createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  const send = (code, body) => { res.writeHead(code, { 'content-type': 'application/json', 'cache-control': 'no-store' }); res.end(JSON.stringify(body)); };
  const ready = readiness(build, state);
  if (url.pathname === '/ready') return send(ready.ok ? 200 : 503, { ...ready, version: build.version, slot });
  if (url.pathname === '/version') return send(200, { version: build.version, slot });
  if (url.pathname === '/checkout') {
    if (!ready.ok) return send(500, { error: 'checkout failed', why: ready.why, version: build.version });
    const groups = (url.searchParams.get('group') ?? '').split(',').filter(Boolean);
    const isNew = build.version !== '1' && flagIsOn(state.flag, url.searchParams.get('user') ?? 'guest', groups);
    return send(200, { version: build.version, slot, checkout: isNew ? 'new' : 'old' });
  }
  return send(200, { app: 'tiffinlane-checkout', version: build.version, slot });
}).listen(Number(env.PORT ?? 8080), () => console.log(`checkout v${build.version} (${slot}) listening`));
