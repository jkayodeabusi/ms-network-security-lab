# T1·12: threat notes

| Threat | Example at Pennyloft | Control in this lab | Left for later |
|---|---|---|---|
| **Spoofing:** a leaked key or link | a year-long SAS in a chat message | Shared Key off (HTTP 403 on the live run) | user delegation SAS revocation drill |
| **Tampering:** invoices changed | someone edits last month's invoice | immutability policy | lock the policy (not in a lab) |
| **Repudiation** | "nobody touched the orders" | SQL auditing and storage logs to Log Analytics | alert rules (T1·25) |
| **Information disclosure:** the AI reads too much | the pipeline lists invoices | its identity reads `ai-ingest` only | private endpoints (networking episodes) |
| **Denial of service:** scan cap reached | a flood of uploads | strict gate holds them | an alert on held files and on the cap |
| **Elevation of privilege:** password sign-in | a shared SQL admin password | Entra-only authentication | PIM for the admin group (T1·02) |

## AI-specific
- **[AI workload] The AI reads what strangers send.** Scanning finds malware. It does not find a hidden instruction in a
  picture or a document; that is Prompt Shields (T1·15).
- **"Not marked malicious" isn't "passed".** Write the gate for the second one.
