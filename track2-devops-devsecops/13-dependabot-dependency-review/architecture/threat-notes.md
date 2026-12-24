# T2·13: threat notes

| Threat | Example at Larkmoor Freight | Control in this lab | Left for later |
|---|---|---|---|
| **A known hole in an indirect package** | `systeminformation`, brought by `pm2` | alerts, sorted by EPSS and CISA's list | reachability analysis (preview) |
| **A new hole walks in** | `jsonpath-plus` 9.0.0, critical | dependency review, required | — |
| **A fix brings a new hole** | Dependabot moved `websocket-driver` to 0.7.5, which has a critical hole | the same gate, for bots too | newest versions instead of smallest fix |
| **A wrong licence walks in** | `mupdf`, AGPL | the licence allow list | licence policies for the whole enterprise |
| **A poisoned new version** | a stolen maintainer account, a bad release for two hours | `cooldown`: 7 days for version updates (GitHub's default is 3) | Dependabot malware alerts, the package firewall (preview) |
| **The gate turned to "warn"** | `warn-only: true` | `verify.ps1` reads the rules on `main` | an owner for the file (T2·02), the rules in another repo |
| **Public disclosure** | an issue titled "SQL injection in your label page" | private vulnerability reporting | a tested answer time |
| **Code that runs at install time** | a `postinstall` script on the build machine | nothing is installed in this lab | T2·06 |

## AI-specific
- [AI workload] An assistant suggests a package with a version from its memory. The gate doesn't ask who wrote the pull request.
- [AI workload] GitHub's Copilot cloud agent checks new packages against the Advisory Database itself. Other assistants may not. Keep the gate for all.
- [AI defender] An alert can be assigned to an agent, which opens a draft pull request. That needs a Code Security licence, on public repos too. Not used.
- [AI defender] EPSS is a machine-learning model. It's a forecast.
