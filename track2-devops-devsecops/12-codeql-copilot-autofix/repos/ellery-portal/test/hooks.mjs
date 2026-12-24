// Stand-ins for the two libraries that talk to a database, so the tests need no install and no server.
import { registerHooks } from 'node:module';
const standIn = { 'pg': new URL('./stand-in-pg.mjs', import.meta.url).href, '@ellery-bay/records': new URL('./stand-in-records.mjs', import.meta.url).href };
registerHooks({ resolve: (name, context, next) => (standIn[name] ? { url: standIn[name], shortCircuit: true } : next(name, context)) });
