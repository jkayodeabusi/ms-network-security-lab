// A tiny checker of our own: tables that every database user can read. CodeQL doesn't read .sql files.
// It writes SARIF, the common format for scan results, so GitHub shows its findings next to CodeQL's.   node checks/grants.mjs > grants.sarif
import { readdirSync, readFileSync } from 'node:fs';

const rule = { id: 'ellery/grant-to-public', name: 'GrantToPublic', shortDescription: { text: 'Table readable by every database user' },
  help: { text: 'Give the right to one role instead: GRANT SELECT ON <table> TO portal_read;' },
  defaultConfiguration: { level: 'warning' }, properties: { tags: ['security'], precision: 'high', 'security-severity': '7.1' } };
const results = [];
for (const f of readdirSync('db').filter((n) => n.endsWith('.sql'))) {
  readFileSync(`db/${f}`, 'utf8').split(/\r?\n/).forEach((line, i) => {
    const m = line.match(/^\s*GRANT\s+.+\s+ON\s+(\w+)\s+TO\s+PUBLIC\b/i);
    if (m) results.push({ ruleId: rule.id, level: 'warning', message: { text: `Every database user can read "${m[1]}".` },
      locations: [{ physicalLocation: { artifactLocation: { uri: `db/${f}` }, region: { startLine: i + 1 } } }] });
  });
}
console.log(JSON.stringify({ $schema: 'https://json.schemastore.org/sarif-2.1.0.json', version: '2.1.0',
  runs: [{ tool: { driver: { name: 'ellery-grants', rules: [rule] } }, results }] }, null, 2));
