# T2·15 · Threat notes

| Threat | Example at Quillon Play | Control in this lab | Left for later |
|---|---|---|---|
| **The exposed hole waits behind thousands of others** | SQL injection in the public search box, number 4,850 | order by where it runs | a time limit per risk level |
| **A repo that isn't connected** | a new organization for one project | "not connected" is said out loud | connect future organizations too; look for running images without a label |
| **A label that lies** | someone builds an image by hand and writes another repo's name on it | images are built in the pipeline only | signed attestations, and a check before running (T2·13) |
| **A strong app in GitHub** | Microsoft's app reads code and writes security alerts | three chosen repos, not all | review installed apps every quarter |
| **A quick infrastructure fix** | public posters, without encryption in transit | a scan on the pull request | make it a required check |
| **A calm risk level** | Defender rated the public hole Low, because it didn't see the exposure | our own map says what is public; ask Explorer what Defender can see | alert on public apps that Defender doesn't know as public |
| **The scanner's own identity** | roles that Defender adds to the subscription | read back which parts are on | review role assignments after switching a plan on or off |

## AI-specific
- [AI defender] Copilot Autofix writes the draft for number one. A test and a person decide. It wrote one line: the visitor's words as a bound parameter. Test and CodeQL agreed.
- [AI attack] Attackers use automation to look at everything that's on the internet. They don't sort by severity either: they try what they can reach.
