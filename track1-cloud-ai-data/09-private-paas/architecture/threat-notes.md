# T1·09: threat notes

| Threat | Example at Oakvane | Control in this lab | Left for later |
|---|---|---|---|
| **Information disclosure:** anonymous read | a scanner finds an open container | public access off (HTTP 403 on the live run) | Azure Policy to deny it (T1·11) |
| **Information disclosure:** copying data out | upload to an account we don't own | service endpoint policy (refused) | the same control for other paths out: a firewall (T1·06) |
| **Spoofing:** a wrong address for a right name | the DNS link is deleted | verify.ps1 checks the resolved address | alert on zone link deletion |
| **Tampering:** public access switched on again | someone "fixes" an outage | the perimeter, and verify.ps1 | Azure Policy deny |
| **Elevation of privilege:** a customer network reaches more than the API | peering would open the network | Private Link service, one port | authentication on the API itself |
| **Repudiation** | "who opened it?" | none here | perimeter access logs and activity log alerts (T1·25) |

## AI-specific
- **[AI workload] The index is a second copy of the records.** The shared private link protects how it is filled, not who
  queries it. The search service here allows one public IP to manage it. Who may query the index is T1·15 and T1·21.
