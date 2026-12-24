// Copies the source and what it needs into dist/. The version is written into the build, so a file can say what it is.
import { cpSync, mkdirSync, writeFileSync } from 'node:fs';
const version = process.argv[2]; if (!version) { console.error('usage: build.mjs <version>'); process.exit(1); }
mkdirSync('dist', { recursive: true });
cpSync('src/console.js', 'dist/console.js'); cpSync('node_modules', 'dist/node_modules', { recursive: true });
writeFileSync('dist/build.json', JSON.stringify({ name: 'orrin-pump-console', version, commit: process.env.GITHUB_SHA ?? 'local' }, null, 2) + '\n');
console.log(`built ${version}`);
