import { run } from './data.mjs';
export class Pool { async query(text, values) { return { rows: run(text, values) }; } }
